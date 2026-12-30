"""Reusable Fourier plans. See docs/fourier-transforms.md."""

from std.bit import bit_reverse, log2_floor
from std.collections import ImmSpan, MutSpan
from std.complex import ComplexFloat64 as C
from std.math import abs, isfinite, ldexp, frexp
from ._binary_scale import _rescale
from ._real_fft import _Twiddles, _ComplexBuffer, _chirp_root


enum FFTError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid transform size, invalid data or result outside binary64."""

    case length
    case nonfinite_input
    case overflow
    case spectrum


def _check_length(n: Int) raises FFTError:
    if n < 1 or n > 1 << 53:
        raise FFTError.length


def _next_power(n: Int) -> Int:
    var m = 1
    while m < n:
        m *= 2
    return m


def _input_scale(peak: Float64) -> Float64:
    # Leave room for unnormalized transforms and a spectral product.
    if peak > 1e150:
        return ldexp(Float64(1), Int32(-512))
    if 0 < peak < 1e-150:
        return ldexp(Float64(1), Int32(512))
    return 1


struct FFTPlan[width: Int = 4](Movable, Sized):
    """Reusable complex DFT at a fixed positive length.

    Own the roots and scratch. A transform borrows the plan exclusively
    and retains no references. Use one plan per simultaneous operation.
    See docs/fourier-transforms.md for bounds and scaling.
    """

    var _n: Int
    var _roots: _Twiddles[Self.width]
    var _chirp: _ComplexBuffer
    var _kernel: _ComplexBuffer
    var _data: _ComplexBuffer

    def __init__(out self, n: Int) raises FFTError:
        """Plan 1..2^53 samples, or raise length. Require enough memory.

        Width 1, 2, 4 (default) or 8. O(n log(1+n)) time and O(n) space.
        """
        comptime assert Self.width in (1, 2, 4, 8), "invalid FFT width"
        _check_length(n)
        self._n = n
        var dyadic = n & (n - 1) == 0
        var m = n if dyadic else _next_power(2 * n - 1)
        self._roots = _Twiddles[Self.width](m)
        self._data = _ComplexBuffer(m)
        self._chirp = _ComplexBuffer(0 if dyadic else n)
        self._kernel = _ComplexBuffer(0 if dyadic else m)
        if dyadic:
            return
        # The two signed lag ranges are disjoint modulo m. Embed the
        # inverse transform's 1/m in the fixed convolution kernel.
        var phase = 0
        for j in range(n):
            var c, s = _chirp_root(phase, n)
            self._chirp.real[j] = c
            self._chirp.imag[j] = -s
            self._kernel.real[j] = c / Float64(m)
            self._kernel.imag[j] = s / Float64(m)
            if j:
                self._kernel.real[m - j] = self._kernel.real[j]
                self._kernel.imag[m - j] = self._kernel.imag[j]
            phase += 2 * j + 1
            if phase >= 2 * n:
                phase -= 2 * n
        self._roots.transform_permuted[False](self._kernel)

    def __len__(self) -> Int:
        """Return the input and output length in O(1)."""
        return self._n

    def _rotate(mut self):
        for j in range(self._n):
            var a = self._data.real[j]
            var b = self._data.imag[j]
            var c = self._chirp.real[j]
            var s = self._chirp.imag[j]
            self._data.real[j] = c.fma(a, -s * b)
            self._data.imag[j] = c.fma(b, s * a)

    def _transform(mut self):
        # The first n slots hold this input. Nothing from prior uses
        # survives the zero fill or participates in a later operation.
        var padded = len(self._data.real)
        if padded == self._n:
            self._roots.transform[False](self._data)
            return
        self._rotate()
        for j in range(self._n, padded):
            self._data.real[j] = 0
            self._data.imag[j] = 0
        self._roots.transform_permuted[False](self._data)
        self._data.multiply[Self.width](self._kernel)
        self._roots.transform_permuted[True](self._data)
        self._rotate()

    def _scale(mut self, scale: Float64):
        if scale != 1:
            for j in range(self._n):
                self._data.real[j] *= scale
                self._data.imag[j] *= scale

    def _finish[inverse: Bool](mut self, scale: Float64) raises FFTError:
        if inverse or scale != 1:
            var undo = 1 / scale
            comptime if inverse:
                undo /= Float64(self._n)
            for j in range(self._n):
                self._data.real[j] *= undo
                self._data.imag[j] *= -undo if inverse else undo
            # Only restoring a large input can increase the bound.
            if scale < 1:
                for j in range(self._n):
                    if not (
                        isfinite(self._data.real[j])
                        and isfinite(self._data.imag[j])
                    ):
                        raise FFTError.overflow

    def _compute[inverse: Bool](mut self, x: ImmSpan[C, _]) raises FFTError:
        if len(x) != self._n:
            raise FFTError.length
        var peak: Float64 = 0
        for j in range(self._n):
            var z = x[j]
            if not (isfinite(z.re) and isfinite(z.im)):
                raise FFTError.nonfinite_input
            self._data.real[j] = z.re
            self._data.imag[j] = -z.im if inverse else z.im
            peak = max(peak, abs(z.re), abs(z.im))
        var scale = _input_scale(peak)
        self._scale(scale)
        if self._scatter():
            self._roots.transform_permuted[False](self._data)
        else:
            self._transform()
        self._finish[inverse](scale)

    def _scatter(self) -> Bool:
        return (
            Self.width > 1 and self._n >= 4 and len(self._data.real) == self._n
        )

    def _bin(self, j: Int) -> C:
        return C(self._data.real[j], self._data.imag[j])

    def _store(self, outbuf: MutSpan[C, _]):
        if self._scatter():
            # The two highest input bits become the low output bits.
            # Read four linear streams and emit complete groups of four.
            var q = self._n // 4
            var shift = UInt64(64) - log2_floor(UInt64(self._n))
            for j in range(q):
                var k = Int(bit_reverse(UInt64(j)) >> shift)
                outbuf[k] = self._bin(j)
                outbuf[k + 1] = self._bin(j + 2 * q)
                outbuf[k + 2] = self._bin(j + q)
                outbuf[k + 3] = self._bin(j + 3 * q)
        else:
            for j in range(self._n):
                outbuf[j] = self._bin(j)

    def forward(mut self, x: ImmSpan[C, _]) raises FFTError -> List[C]:
        """Unnormalized negative-sign DFT of n finite complex values.

        Return a new owned list. O(n log(1+n)) work, O(n) output.
        Raise length, nonfinite_input or overflow. Input is unchanged.
        """
        self._compute[False](x)
        var y = List[C](length=self._n, fill=C(0))
        self._store(y)
        return y^

    def forward_into(
        mut self, x: ImmSpan[C, _], dst: MutSpan[C, _]
    ) raises FFTError:
        """As forward, writing n disjoint output slots on success only.

        Both lengths must match. O(1) additional space beyond the plan.
        """
        if len(dst) != self._n:
            raise FFTError.length
        self._compute[False](x)
        self._store(dst)

    def forward_inplace(mut self, x: MutSpan[C, _]) raises FFTError:
        """As forward, replacing all n inputs only on success.

        O(1) additional space beyond the plan.
        """
        self._compute[False](x)
        self._store(x)

    def inverse(mut self, x: ImmSpan[C, _]) raises FFTError -> List[C]:
        """Normalized positive-sign DFT of n finite complex values.

        Return a new owned list. O(n log(1+n)) work, O(n) output.
        Raise length, nonfinite_input or overflow. Input is unchanged.
        """
        self._compute[True](x)
        var y = List[C](length=self._n, fill=C(0))
        self._store(y)
        return y^

    def inverse_into(
        mut self, x: ImmSpan[C, _], dst: MutSpan[C, _]
    ) raises FFTError:
        """As inverse, writing n disjoint output slots on success only.

        Both lengths must match. O(1) additional space beyond the plan.
        """
        if len(dst) != self._n:
            raise FFTError.length
        self._compute[True](x)
        self._store(dst)

    def inverse_inplace(mut self, x: MutSpan[C, _]) raises FFTError:
        """As inverse, replacing all n inputs only on success.

        O(1) additional space beyond the plan.
        """
        self._compute[True](x)
        self._store(x)


struct RealFFTPlan[width: Int = 4](Movable, Sized):
    """Reusable real transforms with an explicit original length.

    Own the workspace. Each transform borrows it exclusively and
    retains no inputs. See docs/fourier-transforms.md.
    """

    var _n: Int
    var _fft: FFTPlan[Self.width]
    var _turn: List[C]

    def __init__(out self, n: Int) raises FFTError:
        """Plan 1..2^53 real samples at width 1, 2, 4 (default) or 8.

        Raise length outside the interval. Require sufficient memory.
        O(n log(1+n)) time and O(n) space.
        """
        _check_length(n)
        self._n = n
        var even = n % 2 == 0
        self._fft = FFTPlan[Self.width](n // 2 if even else n)
        self._turn = List[C]()
        if even:
            self._turn.reserve(n // 4 + 1)
            for k in range(n // 4 + 1):
                var c, s = _chirp_root(2 * k, n)
                self._turn.append(C(-s, -c))

    def __len__(self) -> Int:
        """Original number of real samples, in O(1)."""
        return self._n

    def bins(self) -> Int:
        """Number of stored complex frequencies, floor(n/2)+1, in O(1)."""
        return self._n // 2 + 1

    def _fold[inverse: Bool](mut self):
        # Even length only. Slot zero holds DC and Nyquist together.
        var h = self._n // 2
        var a = self._fft._data.real[0]
        var b = self._fft._data.imag[0]
        var f = Float64(0.5 if inverse else 1.0)
        self._fft._data.real[0] = (a + b) * f
        self._fft._data.imag[0] = (a - b) * f
        for k in range(1, h // 2 + 1):
            # Read both old bins before writing either half of the pair.
            var x = C(self._fft._data.real[k], self._fft._data.imag[k])
            var y = C(self._fft._data.real[h - k], -self._fft._data.imag[h - k])
            var phase = self._turn[k]
            comptime if inverse:
                phase = phase.conj()
            var e = x + y
            var t = phase * (x - y)
            var lo = (e + t) * Float64(0.5)
            var hi = (e - t) * Float64(0.5)
            self._fft._data.real[k] = lo.re
            self._fft._data.imag[k] = lo.im
            self._fft._data.real[h - k] = hi.re
            self._fft._data.imag[h - k] = -hi.im

    def _forward(mut self, x: ImmSpan[Float64, _]) raises FFTError:
        if len(x) != self._n:
            raise FFTError.length
        var peak = _peak[Self.width](x)
        if self._n % 2:
            for j in range(self._n):
                self._fft._data.real[j] = x[j]
                self._fft._data.imag[j] = 0
        else:
            for j in range(self._n // 2):
                self._fft._data.real[j] = x[2 * j]
                self._fft._data.imag[j] = x[2 * j + 1]
        var scale = _input_scale(peak)
        self._fft._scale(scale)
        self._fft._transform()
        if self._n % 2 == 0:
            self._fold[False]()
        self._fft._finish[False](scale)

    def _spectrum(self, dst: MutSpan[C, _]):
        dst[0] = C(self._fft._data.real[0])
        var stop = self.bins()
        if self._n % 2 == 0:
            stop -= 1
            dst[stop] = C(self._fft._data.imag[0])
        for k in range(1, stop):
            dst[k] = C(self._fft._data.real[k], self._fft._data.imag[k])

    def _inverse(mut self, x: ImmSpan[C, _]) raises FFTError:
        if len(x) != self.bins():
            raise FFTError.length
        var h = self._n // 2
        var peak: Float64 = 0
        for z in x:
            if not (isfinite(z.re) and isfinite(z.im)):
                raise FFTError.nonfinite_input
            peak = max(peak, abs(z.re), abs(z.im))
        if x[0].im != 0 or (self._n % 2 == 0 and x[h].im != 0):
            raise FFTError.spectrum
        var scale = _input_scale(peak)
        if self._n % 2:
            # Load the conjugated full spectrum.
            self._fft._data.real[0] = x[0].re
            self._fft._data.imag[0] = 0
            for j in range(1, h + 1):
                self._fft._data.real[j] = x[j].re
                self._fft._data.imag[j] = -x[j].im
                self._fft._data.real[self._n - j] = x[j].re
                self._fft._data.imag[self._n - j] = x[j].im
            self._fft._scale(scale)
        else:
            self._fft._data.real[0] = x[0].re
            self._fft._data.imag[0] = x[h].re
            for j in range(1, h):
                self._fft._data.real[j] = x[j].re
                self._fft._data.imag[j] = x[j].im
            self._fft._scale(scale)
            self._fold[True]()
            for j in range(h):
                self._fft._data.imag[j] = -self._fft._data.imag[j]
        self._fft._transform()
        self._fft._finish[True](scale)

    def _samples(self, dst: MutSpan[Float64, _]):
        if self._n % 2:
            for j in range(self._n):
                dst[j] = self._fft._data.real[j]
        else:
            for j in range(self._n // 2):
                dst[2 * j] = self._fft._data.real[j]
                dst[2 * j + 1] = self._fft._data.imag[j]

    def forward(mut self, x: ImmSpan[Float64, _]) raises FFTError -> List[C]:
        """Borrow n finite values. Return bins 0..floor(n/2) in a new list.

        O(n log(1+n)) work and O(n) output. Raise length, nonfinite_input
        or overflow. No normalization.
        """
        self._forward(x)
        var y = List[C](length=self.bins(), fill=C(0))
        self._spectrum(y)
        return y^

    def forward_into(
        mut self, x: ImmSpan[Float64, _], dst: MutSpan[C, _]
    ) raises FFTError:
        """As forward, atomically writing bins() disjoint output slots.

        O(1) extra space beyond the plan. Wrong sizes raise length.
        """
        if len(dst) != self.bins():
            raise FFTError.length
        self._forward(x)
        self._spectrum(dst)

    def inverse(mut self, x: ImmSpan[C, _]) raises FFTError -> List[Float64]:
        """Borrow bins() finite values. Return n real samples, normalized.

        Require real DC and (even n only) Nyquist, else raise spectrum.
        Also raise length, nonfinite_input or overflow. O(n log(1+n))
        work and O(n) owned output.
        """
        self._inverse(x)
        var y = List[Float64](length=self._n, fill=0)
        self._samples(y)
        return y^

    def inverse_into(
        mut self, x: ImmSpan[C, _], dst: MutSpan[Float64, _]
    ) raises FFTError:
        """As inverse, atomically writing n disjoint output slots.

        O(1) extra space beyond the plan. Wrong sizes raise length.
        """
        if len(dst) != self._n:
            raise FFTError.length
        self._inverse(x)
        self._samples(dst)

    def _energy(mut self, x: ImmSpan[Float64, _]) raises FFTError:
        self._forward(x)
        # Scale one factor first so X^2 need not fit before division by n.
        var f = Float64(1) / Float64(self._n)
        var a = self._fft._data.real[0]
        self._fft._data.real[0] = a * (a * f)
        if not isfinite(self._fft._data.real[0]):
            raise FFTError.overflow
        var end = self.bins()
        if self._n % 2 == 0:
            end -= 1
            var b = self._fft._data.imag[0]
            self._fft._data.imag[0] = b * (b * f)
            if not isfinite(self._fft._data.imag[0]):
                raise FFTError.overflow
        # Each remaining bin stands for a conjugate pair.
        f *= 2
        var k = 1
        while end - k >= Self.width:
            self._pair_energy[Self.width](k, f)
            k += Self.width
        comptime if Self.width > 1:
            while k < end:
                self._pair_energy[1](k, f)
                k += 1

    def _pair_energy[w: Int](mut self, k: Int, f: Float64) raises FFTError:
        # SAFETY: k..k+w are paired frequencies below the packed endpoint.
        var rp = self._fft._data.real.unsafe_ptr()
        var re = rp.unsafe_load[width=w](k)
        var im = self._fft._data.imag.unsafe_ptr().unsafe_load[width=w](k)
        var value = re.fma(re * f, im * (im * f))
        if not isfinite(value).reduce_and():
            raise FFTError.overflow
        rp.unsafe_store[width=w](k, value)

    def _store_energy(self, dst: MutSpan[Float64, _]):
        var end = self.bins()
        if self._n % 2 == 0:
            end -= 1
            dst[end] = self._fft._data.imag[0]
        for k in range(end):
            dst[k] = self._fft._data.real[k]

    def energy(
        mut self, x: ImmSpan[Float64, _]
    ) raises FFTError -> List[Float64]:
        """Borrow n real samples. Return bins() owned one-sided energies.

        Divide squared bin magnitudes by n, doubling conjugate pairs.
        Raise length, nonfinite_input or overflow as for forward.
        O(n log(1+n)) time and O(n) output space.
        """
        self._energy(x)
        var y = List[Float64](length=self.bins(), fill=0)
        self._store_energy(y)
        return y^

    def energy_into(
        mut self, x: ImmSpan[Float64, _], dst: MutSpan[Float64, _]
    ) raises FFTError:
        """As energy, writing bins() disjoint values only on success.

        O(1) extra space beyond the plan. Wrong sizes raise length.
        """
        if len(dst) != self.bins():
            raise FFTError.length
        self._energy(x)
        self._store_energy(dst)


def energy_spectrum[
    width: Int = 4
](x: ImmSpan[Float64, _]) raises FFTError -> List[Float64]:
    """Borrow n samples and return an owned one-sided energy spectrum.

    Empty gives empty. Otherwise use RealFFTPlan.energy and its errors,
    n <= 2^53. O(1+n log(1+n)) work and O(1+n) space.
    """
    if not len(x):
        return List[Float64]()
    var plan = RealFFTPlan[width](len(x))
    return plan.energy(x)


def _product_length(a: Int, b: Int, capacity: Int) raises FFTError -> Int:
    if not a or not b:
        return 0
    if a > capacity or b > capacity - a + 1:
        raise FFTError.length
    return a + b - 1


def _peak[w: Int](x: ImmSpan[Float64, _]) raises FFTError -> Float64:
    # Max of absolute finite values is exact, regardless of lane grouping.
    var valid = SIMD[.bool, w](fill=True)
    var peaks = SIMD[.float64, w](0)
    var i = 0
    while len(x) - i >= w:
        # SAFETY: this full group fits inside the borrowed span.
        var v = x.unsafe_ptr().unsafe_load[width=w](i)
        valid &= isfinite(v)
        var magnitude = abs(v)
        peaks = magnitude.gt(peaks).select(magnitude, peaks)
        i += w
    if not valid.reduce_and():
        raise FFTError.nonfinite_input
    var peak = peaks.reduce_max()
    comptime if w > 1:
        while i < len(x):
            if not isfinite(x[i]):
                raise FFTError.nonfinite_input
            peak = max(peak, abs(x[i]))
            i += 1
    return peak


def _sample[
    reverse: Bool, cyclic: Bool
](x: ImmSpan[Float64, _], j: Int) -> Float64:
    comptime if reverse:
        comptime if cyclic:
            return x[0] if j == 0 else x[len(x) - j]
        else:
            return x[len(x) - 1 - j]
    else:
        return x[j]


def _embed[
    reverse: Bool = False, cyclic: Bool = False
](mut outbuf: List[Float64], x: ImmSpan[Float64, _], e: Int):
    if -1022 <= -e <= 1023:
        var scale = ldexp(Float64(1), Int32(-e))
        for j in range(len(x)):
            outbuf[j] = _sample[reverse, cyclic](x, j) * scale
    else:
        for j in range(len(x)):
            outbuf[j] = _rescale(_sample[reverse, cyclic](x, j), -e)
    for j in range(len(x), len(outbuf)):
        outbuf[j] = 0


struct ConvolutionPlan[width: Int = 4](Movable):
    """Reusable real linear convolution and correlation with owned scratch.

    Borrow exclusively to multiply, without retaining inputs. The capacity
    is the maximum output length. See docs/fourier-transforms.md.
    """

    var _limit: Int
    var _roots: _Twiddles[Self.width]
    var _data: _ComplexBuffer

    def __init__(out self, capacity: Int) raises FFTError:
        """Plan 1..2^53 coefficients at width 1, 2, 4 (default) or 8.

        Raise length otherwise. Require sufficient memory. O(capacity)
        time and space.
        """
        comptime assert Self.width in (1, 2, 4, 8), "invalid FFT width"
        _check_length(capacity)
        self._limit = capacity
        var n = _next_power(capacity)
        self._roots = _Twiddles[Self.width](n)
        self._data = _ComplexBuffer(n)

    def capacity(self) -> Int:
        """Maximum output length in O(1)."""
        return self._limit

    def _square[w: Int](mut self):
        # SAFETY: n is a power of two, w divides n. Read both parts
        # of every disjoint full group before overwriting either one.
        var re = self._data.real.unsafe_ptr()
        var im = self._data.imag.unsafe_ptr()
        for i in range(0, len(self._data.real), w):
            var a = re.unsafe_load[width=w](i)
            var b = im.unsafe_load[width=w](i)
            re.unsafe_store[width=w](i, (a - b) * (a + b))
            im.unsafe_store[width=w](i, (a + a) * b)

    def _compute[
        cyclic: Bool = False, correlate: Bool = False
    ](
        mut self, a: ImmSpan[Float64, _], b: ImmSpan[Float64, _], count: Int
    ) raises FFTError:
        if not count:
            return
        var x = _peak[Self.width](a)
        var y = _peak[Self.width](b)
        if x == 0 or y == 0:
            for j in range(count):
                self._data.real[j] = 0
            return
        if len(a) == 1 or len(b) == 1:
            for j in range(count):
                var v = (
                    a[0] * b[j] if len(a)
                    == 1 else _sample[correlate, cyclic](a, j) * b[0]
                )
                if not isfinite(v):
                    raise FFTError.overflow
                self._data.real[j] = v
            return
        # Normalize the signals independently. The imaginary component
        # of the circular square of (a+i*b) is twice the desired product.
        var ea = Int(frexp(x)[1])
        var eb = Int(frexp(y)[1])
        _embed[correlate, cyclic](self._data.real, a, ea)
        _embed(self._data.imag, b, eb)
        self._roots.transform_permuted[False](self._data)
        var m = len(self._data.real)
        if m >= Self.width:
            self._square[Self.width]()
        else:
            self._square[1]()
        self._roots.transform_permuted[True](self._data)
        comptime if cyclic:
            if count != m:
                # The padded product ends at 2*count-2. Combine aliases
                # at the working scale, before testing for overflow.
                for j in range(count - 1):
                    self._data.imag[j] += self._data.imag[j + count]
        var shift = ea + eb - 1 - Int(log2_floor(UInt64(m)))
        if -1022 <= shift <= 1023:
            var undo = ldexp(Float64(1), Int32(shift))
            var j = 0
            var src = self._data.imag.unsafe_ptr()
            var dst = self._data.real.unsafe_ptr()
            while count - j >= Self.width:
                # SAFETY: both arrays have m >= count entries. Only complete
                # groups use the vector path, with no alignment assumption.
                var v = src.unsafe_load[width=Self.width](j) * undo
                if not isfinite(v).reduce_and():
                    raise FFTError.overflow
                dst.unsafe_store[width=Self.width](j, v)
                j += Self.width
            comptime if Self.width > 1:
                while j < count:
                    var v = self._data.imag[j] * undo
                    if not isfinite(v):
                        raise FFTError.overflow
                    self._data.real[j] = v
                    j += 1
        else:
            for j in range(count):
                var v = _rescale(self._data.imag[j], shift)
                if not isfinite(v):
                    raise FFTError.overflow
                self._data.real[j] = v

    def apply(
        mut self, a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]
    ) raises FFTError -> List[Float64]:
        """Borrow factors and return a new list of len(a)+len(b)-1 values.

        Either empty gives empty without inspecting samples. Raise length
        above capacity c, nonfinite_input on nonfinite data and overflow
        for nonfinite outputs. O(c log(1+c)) work plus output space.
        """
        var n = _product_length(len(a), len(b), self._limit)
        self._compute(a, b, n)
        return self._result(n)

    def _result(self, n: Int) -> List[Float64]:
        var y = List[Float64](capacity=n)
        for i in range(n):
            y.append(self._data.real[i])
        return y^

    def apply_into(
        mut self,
        a: ImmSpan[Float64, _],
        b: ImmSpan[Float64, _],
        dst: MutSpan[Float64, _],
    ) raises FFTError:
        """As apply, atomically filling a disjoint, exactly sized buffer.

        Raise length on a size mismatch. O(1) space beyond the plan.
        """
        self._write[False](a, b, dst)

    def correlate(
        mut self, a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]
    ) raises FFTError -> List[Float64]:
        """Borrow factors and return an owned list in ascending lag order.

        Lag k sums a[j]*b[j+k] over valid pairs. For nonempty inputs the
        first lag is 1-len(a), the last len(b)-1. Either empty gives empty.
        Same errors and O(c log(1+c)) cost as apply at capacity c.
        """
        var n = _product_length(len(a), len(b), self._limit)
        self._compute[False, True](a, b, n)
        return self._result(n)

    def correlate_into(
        mut self,
        a: ImmSpan[Float64, _],
        b: ImmSpan[Float64, _],
        dst: MutSpan[Float64, _],
    ) raises FFTError:
        """As correlate, writing a disjoint, exactly sized buffer on success.

        Raise length on a size mismatch. O(1) space beyond the plan.
        """
        self._write[True](a, b, dst)

    def _write[
        correlate: Bool
    ](
        mut self,
        a: ImmSpan[Float64, _],
        b: ImmSpan[Float64, _],
        dst: MutSpan[Float64, _],
    ) raises FFTError:
        var n = _product_length(len(a), len(b), self._limit)
        if len(dst) != n:
            raise FFTError.length
        self._compute[False, correlate](a, b, n)
        for i in range(n):
            dst[i] = self._data.real[i]


def linear_convolution[
    width: Int = 4
](a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]) raises FFTError -> List[
    Float64
]:
    """Full real convolution at width 1, 2, 4 (default) or 8.

    Borrow finite factors. Either empty gives empty without reading the
    other. Otherwise return n=len(a)+len(b)-1 owned values. Raise length
    above 2^53, nonfinite_input or overflow. O(1+n log(1+n)) time,
    O(1+n) space. Require sufficient memory.
    """
    var n = _product_length(len(a), len(b), 1 << 53)
    if not n:
        return List[Float64]()
    var plan = ConvolutionPlan[width](n)
    return plan.apply(a, b)


def linear_correlation[
    width: Int = 4
](a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]) raises FFTError -> List[
    Float64
]:
    """Real correlation in ascending lag order at width 1, 2, 4 (default) or 8.

    Borrow finite factors. Either empty gives empty without reading the
    other. Otherwise return n=len(a)+len(b)-1 owned values. Raise length
    above 2^53, nonfinite_input or overflow. O(1+n log(1+n)) time,
    O(1+n) space. Require sufficient memory.
    """
    var n = _product_length(len(a), len(b), 1 << 53)
    if not n:
        return List[Float64]()
    var plan = ConvolutionPlan[width](n)
    return plan.correlate(a, b)


struct CircularPlan[width: Int = 4](Movable, Sized):
    """Fixed-period real products with owned Fourier scratch.

    Borrow exclusively per call. Results never refer to the inputs or plan.
    See docs/circular-transforms.md for indexing, scaling and error bounds.
    """

    var _n: Int
    var _product: ConvolutionPlan[Self.width]

    def __init__(out self, n: Int) raises FFTError:
        """Plan 1..2^52 samples or raise length. Require enough memory.

        O(n) time and space. Use width 1, 2, 4 (default) or 8.
        """
        if n < 1 or n > 1 << 52:
            raise FFTError.length
        self._n = n
        self._product = ConvolutionPlan[Self.width](
            n if n & (n - 1) == 0 else 2 * n - 1
        )

    def __len__(self) -> Int:
        """Return the period in O(1)."""
        return self._n

    def _compute[
        correlate: Bool = False
    ](mut self, a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]) raises FFTError:
        if len(a) != self._n or len(b) != self._n:
            raise FFTError.length
        self._product._compute[True, correlate](a, b, self._n)

    def convolve(
        mut self, a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]
    ) raises FFTError -> List[Float64]:
        """Borrow n real samples each. Return an owned n-point cyclic product.

        Bin k sums a[j]*b[(k-j) mod n]. Raise length, nonfinite_input
        or overflow for mismatched sizes, nonfinite inputs or nonfinite
        results. O(n log(1+n)) time and constant scratch beyond the plan.
        """
        self._compute(a, b)
        return self._product._result(self._n)

    def convolve_into(
        mut self,
        a: ImmSpan[Float64, _],
        b: ImmSpan[Float64, _],
        dst: MutSpan[Float64, _],
    ) raises FFTError:
        """As convolve, filling a disjoint n-sample destination on success only.

        Raise length on a destination mismatch. O(1) space beyond the plan.
        """
        self._write[False](a, b, dst)

    def correlate(
        mut self, a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]
    ) raises FFTError -> List[Float64]:
        """Borrow n real samples each. Return an owned n-point correlation.

        Lag k sums a[j]*b[(j+k) mod n]. Same errors and O(n log(1+n))
        time as convolve. Constant scratch beyond the plan.
        """
        self._compute[True](a, b)
        return self._product._result(self._n)

    def correlate_into(
        mut self,
        a: ImmSpan[Float64, _],
        b: ImmSpan[Float64, _],
        dst: MutSpan[Float64, _],
    ) raises FFTError:
        """As correlate, writing a disjoint n-sample destination on success.

        Raise length on a destination mismatch. O(1) space beyond the plan.
        """
        self._write[True](a, b, dst)

    def _write[
        correlate: Bool
    ](
        mut self,
        a: ImmSpan[Float64, _],
        b: ImmSpan[Float64, _],
        dst: MutSpan[Float64, _],
    ) raises FFTError:
        if len(dst) != self._n:
            raise FFTError.length
        self._compute[correlate](a, b)
        for i in range(self._n):
            dst[i] = self._product._data.real[i]


def circular_convolution[
    width: Int = 4
](a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]) raises FFTError -> List[
    Float64
]:
    """Borrow equal real sequences. Return their owned circular convolution.

    Two empty inputs give empty. Otherwise use CircularPlan.convolve
    with its errors and n <= 2^52. O(1+n log(1+n)) time and O(1+n) space.
    """
    if len(a) != len(b):
        raise FFTError.length
    if not len(a):
        return List[Float64]()
    var plan = CircularPlan[width](len(a))
    return plan.convolve(a, b)


def circular_correlation[
    width: Int = 4
](a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]) raises FFTError -> List[
    Float64
]:
    """Borrow equal real sequences. Return their owned circular correlation.

    Two empty inputs give empty. Otherwise use CircularPlan.correlate
    with its errors and n <= 2^52. O(1+n log(1+n)) time and O(1+n) space.
    """
    if len(a) != len(b):
        raise FFTError.length
    if not len(a):
        return List[Float64]()
    var plan = CircularPlan[width](len(a))
    return plan.correlate(a, b)
