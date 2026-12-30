"""Reusable Fourier plans. See docs/fourier-transforms.md."""

from std.collections import ImmSpan, MutSpan
from std.complex import ComplexFloat64 as C
from std.math import abs, isfinite, ldexp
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
        self._roots.transform[False](self._kernel)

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
        if padded != self._n:
            self._rotate()
            for j in range(self._n, padded):
                self._data.real[j] = 0
                self._data.imag[j] = 0
        self._roots.transform[False](self._data)
        if padded != self._n:
            self._data.multiply[Self.width](self._kernel)
            self._roots.transform[True](self._data)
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
        self._transform()
        self._finish[inverse](scale)

    def _store(self, outbuf: MutSpan[C, _]):
        for j in range(self._n):
            outbuf[j] = C(self._data.real[j], self._data.imag[j])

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
        var peak: Float64 = 0
        for a in x:
            if not isfinite(a):
                raise FFTError.nonfinite_input
            peak = max(peak, abs(a))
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
