"""Periodic trigonometric interpolation and finite sinc reconstruction."""

from std.collections import ImmSpan
from std.math import pi, tau, cos, sin, isfinite, remainder, round, frexp, ldexp
from std.sys import simd_width_of
from .interpolation import (
    InterpolationError,
    _UniformAxis,
    _observations,
    _restore_scale,
    _finite_result,
)
from ._compensated import _Compensated
from .series_sum import SeriesAccumulator, CompensatedSeries
from ._real_fft import _real_fft


struct _Samples(Copyable, Movable):
    var data: List[Float64]
    var start: Float64
    var step: Float64
    var last: Float64
    var shift: Int

    def __init__(
        out self, values: ImmSpan[Float64, _], origin: Float64, spacing: Float64
    ) raises InterpolationError:
        var n = len(values)
        if n == 0:
            raise InterpolationError.invalid_shape
        if n == 1:
            if not isfinite(origin) or not isfinite(spacing) or spacing <= 0:
                raise InterpolationError.invalid_axis
            self.last = origin
        else:
            self.last = _UniformAxis(origin, spacing, n).end
        self.start = origin
        self.step = spacing
        self.data = _observations(values)
        var peak = Float64(0)
        for y in values:
            peak = max(peak, abs(y))
        # Reserve enough headroom for the largest feasible convolution,
        # squared coefficients and two frequency factors. Also lift tiny
        # inputs above the subnormal range before transforming.
        self.shift = 0
        if peak > 1e90 or (peak != 0 and peak < 1e-90):
            self.shift = min(1023, max(-1022, Int(frexp(peak)[1])))

    def scale(self) -> Float64:
        return ldexp(Float64(1), Int32(self.shift))

    def at_knots[
        w: SIMDLength
    ](self, indices: SIMD[.int, w]) -> SIMD[.float64, w]:
        var out = SIMD[.float64, w](0)
        for j in range(w):
            out[j] = self.data[Int(indices[j])]
        return out

    def knot(self, t: Float64) -> Int:
        # Rounded grid addresses are fixed points. _UniformAxis bounds
        # their coordinate error by one, so two candidates suffice.
        if t < self.start or t > self.last:
            return -1
        var i = Int((t - self.start) / self.step)
        if Float64(i).fma(self.step, self.start) == t:
            return i
        if (
            i + 1 < len(self.data)
            and Float64(i + 1).fma(self.step, self.start) == t
        ):
            return i + 1
        return -1


def _scale[
    power: Int
](x: Float64, shift: Int, h: Float64) raises InterpolationError -> Float64:
    # Restore a binary amplitude and multiply by h^power. Avoid
    # constructing h*h or its reciprocal for extreme spacings.
    if x == 0:
        return x
    comptime if power == 0:
        if shift == 0:
            return _finite_result(x)
        return _restore_scale(_finite_result(x), shift)
    else:
        if shift == 0:
            comptime if power == 1:
                return _finite_result(x * h)
            elif power == -1:
                return _finite_result(x / h)
            elif power == -2:
                if 1e-100 < h < 1e100:
                    return _finite_result(x / (h * h))
        var split = frexp(h)
        var y = x
        comptime if power == 1:
            y *= split[0]
        else:
            comptime for _ in range(-power):
                y /= split[0]
        return _restore_scale(_finite_result(y), shift + Int(split[1]) * power)


def _batch[
    w: Int
](
    queries: ImmSpan[Float64, _],
    kernel: Some[
        def(SIMD[.float64, w]) raises InterpolationError -> SIMD[.float64, w]
    ],
) raises InterpolationError -> List[Float64]:
    comptime assert w in (1, 2, 4, 8), "invalid cardinal width"
    for t in queries:
        if not isfinite(t):
            raise InterpolationError.nonfinite_argument
    var n = len(queries)
    var out = List[Float64](length=n, fill=0)
    var i = 0
    var src = queries.unsafe_ptr()
    var dst = out.unsafe_ptr()
    while n - i >= w:
        # SAFETY: disjoint live groups of w scalar-aligned values.
        var q = src.unsafe_load[width=w](i)
        dst.unsafe_store[width=w](i, kernel(q))
        i += w
    if i < n:
        var q = SIMD[.float64, w](queries[i])
        for j in range(1, n - i):
            q[j] = queries[i + j]
        var result = kernel(q)
        for j in range(n - i):
            out[i + j] = result[j]
    return out^


struct CardinalTrigonometric[fft_width: Int = simd_width_of[Float64]()](
    Copyable, Movable, Sized
):
    """Trigonometric interpolant through a period of n real samples.

    Own an independent copy. Use the cosine term at the even Nyquist
    frequency. O(n log(1+n)) construction and O(n) storage, scratch
    and copy cost. Queries never mutate the series.
    """

    var _grid: _Samples
    var _period: Float64
    var _mean: Float64
    var _re: List[Float64]
    var _im: List[Float64]

    def __init__(
        out self, values: ImmSpan[Float64, _], origin: Float64, spacing: Float64
    ) raises InterpolationError:
        """Copy n >= 1 finite samples at origin + i*spacing, in order.

        Require finite origin, positive finite spacing, a representable
        strictly increasing uniform grid and finite period n*spacing.
        Reject invalid_shape, invalid_axis or nonfinite_data. Construction
        width may be 1, 2, 4 or 8. Input is borrowed without mutation.
        """
        comptime assert Self.fft_width in (1, 2, 4, 8), "invalid FFT width"
        self._grid = _Samples(values, origin, spacing)
        var n = len(values)
        self._period = Float64(n) * spacing
        if not isfinite(self._period):
            raise InterpolationError.invalid_axis
        self._re = List[Float64]()
        self._im = List[Float64]()
        var scale = self._grid.scale()
        var constant = True
        var total = _Compensated()
        for x in values:
            total.add(x / scale)
            constant &= x == values[0]
        if constant:
            self._mean = values[0] / scale
            return
        self._mean = total.value() / Float64(n)
        var centered = List[Float64](capacity=n)
        for x in values:
            centered.append(x / scale - self._mean)
        var fft = _real_fft[Self.fft_width](centered)
        self._re.reserve(n // 2)
        self._im.reserve(n // 2)
        for k in range(1, n // 2 + 1):
            # Real samples pair k with n-k. The even Nyquist frequency
            # is its own partner and carries a single cosine.
            if 2 * k == n:
                self._re.append(fft.real[k] / Float64(n))
                self._im.append(0)
            else:
                self._re.append(2 * fft.real[k] / Float64(n))
                self._im.append(2 * fft.imag[k] / Float64(n))

    def __len__(self) -> Int:
        """Number of supplied samples in O(1)."""
        return len(self._grid.data)

    def period(self) -> Float64:
        """Positive period n*spacing in O(1)."""
        return self._period

    def integral(self) raises InterpolationError -> Float64:
        """Integrate over one period in O(1). Reject nonfinite results."""
        return _scale[1](self._mean, self._grid.shift, self._period)

    def squared_l2(self) raises InterpolationError -> Float64:
        """Integral of the squared interpolant over one period.

        O(n) time and O(1) scratch. Reject nonfinite results.
        """
        var sum = _Compensated()
        sum.add(self._mean * self._mean)
        for i in range(len(self._re)):
            sum.add((self._re[i] * self._re[i] + self._im[i] * self._im[i]) / 2)
        return _scale[1](sum.value(), 2 * self._grid.shift, self._period)

    def _phase(self, t: Float64, knot: Int) -> Float64:
        if knot >= 0:
            var i = knot if 2 * knot <= len(self) else knot - len(self)
            return Float64(i) / Float64(len(self))
        var diff = t - self._grid.start
        if abs(diff) <= self._period:
            var p = diff / self._period
            if p > 0.5:
                return (diff - self._period) / self._period
            if p < -0.5:
                return (diff + self._period) / self._period
            return p
        # Reduce separately when the argument lies far from the origin,
        # so subtracting cannot erase the phase or overflow.
        var a = remainder(t, self._period)
        var b = remainder(self._grid.start, self._period)
        return remainder(a - b, self._period) / self._period

    def _group[
        w: SIMDLength, //, d: Int
    ](self, t: SIMD[.float64, w]) raises InterpolationError -> SIMD[
        .float64, w
    ]:
        comptime V = SIMD[.float64, w]
        var phase = V(0)
        var knots = SIMD[.int, w](0)
        for j in range(w):
            var i = self._grid.knot(t[j])
            knots[j] = i
            phase[j] = self._phase(t[j], i)
        comptime if d == 0:
            if knots.ge(0).reduce_and():
                return self._grid.at_knots(knots)
        var angle = phase * Float64(tau)
        var c = cos(angle)
        var s = sin(angle)
        c = abs(phase).eq(0.25).select(V(0), c)
        s = abs(phase).eq(0.5).select(V(0), s)
        var re = V(0)
        var im = V(0)
        for i in range(len(self._re) - 1, -1, -1):
            # Horner evaluation of the positive-frequency polynomial.
            # Differentiation multiplies each coefficient by (i*k)^d.
            var a = self._re[i]
            var b = self._im[i]
            comptime if d > 0:
                var weight = Float64(i + 1)
                comptime if d == 2:
                    weight *= weight
                a *= weight
                b *= weight
            var saved = re
            re = c.fma(re, V(a) - s * im)
            im = c.fma(im, V(b) + s * saved)
        var x: V
        comptime if d == 0:
            x = c.fma(re, V(self._mean) - s * im)
        elif d == 1:
            x = -Float64(tau) * c.fma(im, s * re)
        else:
            x = -Float64(tau * tau) * c.fma(re, -s * im)
        for j in range(w):
            comptime if d == 0:
                if knots[j] >= 0:
                    x[j] = self._grid.data[Int(knots[j])]
                    continue
            x[j] = _scale[-d](x[j], self._grid.shift, self._period)
        return x

    def value(self, t: Float64) raises InterpolationError -> Float64:
        """Interpolate any finite t, including periodic continuation.

        Preserve supplied samples at their rounded grid points. Reject
        nonfinite arguments and results. O(n) time, O(1) scratch.
        """
        if not isfinite(t):
            raise InterpolationError.nonfinite_argument
        return self._group[0](t)

    def derivative[
        d: Int = 1
    ](self, t: Float64) raises InterpolationError -> Float64:
        """As value for derivative d = 1 or 2 in physical coordinates."""
        comptime assert d in (1, 2), "invalid trigonometric derivative"
        if not isfinite(t):
            raise InterpolationError.nonfinite_argument
        return self._group[d](t)

    def values[
        width: Int = simd_width_of[Float64]()
    ](self, queries: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Float64
    ]:
        """Own one value per input in order. Empty gives empty.

        Borrow queries without mutation. Check finiteness before evaluating.
        Reject nonfinite results without partial output. O(1+qn) work,
        O(width) scratch and q outputs. Width may be 1, 2, 4 or 8.
        """

        def run(
            x: SIMD[.float64, width]
        ) raises InterpolationError {self} -> SIMD[.float64, width]:
            return self._group[0](x)

        return _batch[width](queries, run)

    def derivatives[
        d: Int = 1, width: Int = simd_width_of[Float64]()
    ](self, queries: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Float64
    ]:
        """As values for the first or second derivative."""
        comptime assert d in (1, 2), "invalid trigonometric derivative"

        def run(
            x: SIMD[.float64, width]
        ) raises InterpolationError {self} -> SIMD[.float64, width]:
            return self._group[d](x)

        return _batch[width](queries, run)


@inline(.always)
def _central_sinc[
    w: SIMDLength, //, prime: Bool
](r: SIMD[.float64, w], s: SIMD[.float64, w], c: SIMD[.float64, w]) -> SIMD[
    .float64, w
]:
    # The nearest sample uses the removable singularity at r=0.
    # Near zero the derivative (cos(pi*r) - sinc(r))/r loses digits.
    comptime V = SIMD[.float64, w]
    var z = r.eq(0).select(V(1), r)
    var y = s / z
    comptime if prime:
        var a = Float64(pi) * r
        var q = a * a
        var p = V(Float64(1.0 / 518918400))
        p = q.fma(p, V(Float64(-1.0 / 3991680)))
        p = q.fma(p, V(Float64(1.0 / 45360)))
        p = q.fma(p, V(Float64(-1.0 / 840)))
        p = q.fma(p, V(Float64(1.0 / 30)))
        p = q.fma(p, V(Float64(-1.0 / 3)))
        return abs(r).lt(0.0625).select(Float64(pi) * a * p, (c - y) / z)
    else:
        return r.eq(0).select(V(1), y)


struct WhittakerShannon[Accumulator: SeriesAccumulator = CompensatedSeries](
    Copyable, Movable, Sized
):
    """Finite cardinal sinc sum on an equally spaced real sample grid.

    Samples outside the supplied sequence are zero. The interpolant
    extends to either side. Construction, copying and storage cost O(n).
    Use a stateless summation policy with independent SIMD lanes.
    """

    var _grid: _Samples
    var _signed: List[Float64]

    def __init__(
        out self, values: ImmSpan[Float64, _], origin: Float64, spacing: Float64
    ) raises InterpolationError:
        """Copy n >= 1 finite samples at origin + i*spacing, in order.

        Require finite origin, positive finite spacing and a representable
        strictly increasing uniform grid. Reject invalid_shape, invalid_axis
        or nonfinite_data. Borrow the input without mutation.
        """
        self._grid = _Samples(values, origin, spacing)
        self._signed = List[Float64](capacity=len(values))
        var unit = self._grid.scale()
        for i in range(len(values)):
            var y = values[i] / unit
            self._signed.append(-y if i % 2 else y)

    def __len__(self) -> Int:
        """Number of supplied samples in O(1)."""
        return len(self._signed)

    def _group[
        w: SIMDLength, //, prime: Bool
    ](self, t: SIMD[.float64, w]) raises InterpolationError -> SIMD[
        .float64, w
    ]:
        comptime V = SIMD[.float64, w]
        var x = V(0)
        var knots = SIMD[.int, w](0)
        for j in range(w):
            var i = self._grid.knot(t[j])
            knots[j] = i
            if i >= 0:
                x[j] = Float64(i)
            else:
                var u = t[j] - self._grid.start
                if isfinite(u):
                    x[j] = u / self._grid.step
                else:
                    x[j] = (
                        (t[j] / 2 - self._grid.start / 2) / self._grid.step
                    ) * 2
                if not isfinite(x[j]):
                    raise InterpolationError.arithmetic_failure
        comptime if not prime:
            if knots.ge(0).reduce_and():
                return self._grid.at_knots(knots)
        # Reduce the phase once per query to a signed half-cell. A
        # floating half-integer test gives parity without an Int cast.
        var center = round(x)
        var r = x - center
        var half = center / 2
        var odd = half.ne(round(half))
        var angle = Float64(pi) * r
        var s = sin(angle) / Float64(pi)
        var c = abs(r).eq(0.5).select(V(0), cos(angle))
        var local = _central_sinc[prime](r, s, c)
        var total = V(0)
        var carry = V(0)
        for i in range(len(self)):
            var nearest = center.eq(Float64(i))
            var z = nearest.select(V(1), x - Float64(i))
            var term: V
            comptime if prime:
                # The only excluded sample is the nearest integer, so
                # every active denominator has magnitude at least 1/2.
                var inverse = 1 / z
                term = (c - s * inverse) * inverse
            else:
                term = s / z
            term = nearest.select(local, term)
            total, carry = Self.Accumulator.add[w](
                total, carry, term * self._signed[i]
            )
        var result = total + carry
        result = odd.select(-result, result)
        for j in range(w):
            comptime if not prime:
                if knots[j] >= 0:
                    result[j] = self._grid.data[Int(knots[j])]
                    continue
            result[j] = _scale[-Int(prime)](
                result[j], self._grid.shift, self._grid.step
            )
        return result

    def value(self, t: Float64) raises InterpolationError -> Float64:
        """Interpolate any finite t with finite normalized coordinate.

        Preserve samples at rounded grid addresses. Reject nonfinite
        arguments and arithmetic failure. O(n) work and O(1) scratch.
        """
        if not isfinite(t):
            raise InterpolationError.nonfinite_argument
        return self._group[False](t)

    def derivative(self, t: Float64) raises InterpolationError -> Float64:
        """As value for the first derivative in physical coordinates."""
        if not isfinite(t):
            raise InterpolationError.nonfinite_argument
        return self._group[True](t)

    def values[
        width: Int = simd_width_of[Float64]()
    ](self, queries: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Float64
    ]:
        """Own one value per input in order. Empty gives empty.

        Borrow queries without mutation. Check finiteness before evaluating.
        Reject arithmetic failure without partial output. O(1+qn) work,
        O(width) scratch and q outputs. Width may be 1, 2, 4 or 8.
        """

        def run(
            x: SIMD[.float64, width]
        ) raises InterpolationError {self} -> SIMD[.float64, width]:
            return self._group[False](x)

        return _batch[width](queries, run)

    def derivatives[
        width: Int = simd_width_of[Float64]()
    ](self, queries: ImmSpan[Float64, _]) raises InterpolationError -> List[
        Float64
    ]:
        """As values for the first derivative."""

        def run(
            x: SIMD[.float64, width]
        ) raises InterpolationError {self} -> SIMD[.float64, width]:
            return self._group[True](x)

        return _batch[width](queries, run)
