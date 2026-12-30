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

    def _execute[inverse: Bool](mut self, peak: Float64) raises FFTError:
        # For the inverse the load has already conjugated the samples.
        var scale = _input_scale(peak)
        if scale != 1:
            for j in range(self._n):
                self._data.real[j] *= scale
                self._data.imag[j] *= scale
        self._transform()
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
        self._execute[inverse](peak)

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
