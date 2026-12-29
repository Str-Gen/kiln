"""Uniform interpolating splines with endpoint derivative constraints."""

from std.collections import Array, ImmSpan
from std.math import frexp, isfinite
from ._binary_scale import _Wide, _rescale
from ._compensated import _Compensated
from .higher_hermite import _basis, _constant_term
from .interpolation import (
    InterpolationError,
    _UniformAxis,
    _observations,
    _finite_result,
)


def _boundary[
    d: Int
](data: Optional[Float64], h: Float64) raises InterpolationError -> _Wide:
    # Convert supplied physical derivatives to unit-grid derivatives.
    if not data:
        return _Wide(0)
    if not isfinite(data.value()):
        raise InterpolationError.nonfinite_data
    var a = _Wide(data.value())
    comptime for _ in range(d):
        a = a * _Wide(h)
    return a


struct _Samples(Copyable, Movable):
    var axis: _UniformAxis
    var y: List[Float64]
    var shift: Int

    def __init__[
        count: Int, //
    ](
        out self,
        axis: _UniformAxis,
        values: ImmSpan[Float64, _],
        edges: Array[_Wide, count],
    ) raises InterpolationError:
        self.axis = axis
        self.y = _observations(values)
        var peak = Float64(0)
        for v in values:
            peak = max(peak, abs(v))
        var e = Int(frexp(peak)[1]) if peak != 0 else -4096
        for edge in edges:
            if edge.fraction != 0:
                e = max(e, edge.exponent)
        # Keep headroom for differences, stencil coefficients and solves.
        self.shift = 0
        if e > 900:
            self.shift = e - 700
        elif -4096 < e < -900:
            self.shift = e
        if self.shift:
            for i in range(len(values)):
                var scaled = _rescale(values[i], -self.shift)
                if _rescale(scaled, self.shift) != values[i]:
                    raise InterpolationError.arithmetic_failure
                self.y[i] = scaled

    def edge(self, value: _Wide) raises InterpolationError -> Float64:
        var scaled = _rescale(value.fraction, value.exponent - self.shift)
        if scaled == 0 and value.fraction != 0:
            raise InterpolationError.arithmetic_failure
        return scaled

    def restore[d: Int](self, v: Float64) raises InterpolationError -> Float64:
        if not self.shift:
            var x = v
            comptime for _ in range(d):
                x /= self.axis.spacing
            return _finite_result(x)
        var a = _Wide(v, self.shift)
        comptime for _ in range(d):
            a = a / _Wide(self.axis.spacing)
        return _finite_result(a.value())

    @inline(.never)
    def close[
        count: Int, //, d: Int
    ](
        self, x: Float64, i: Int, direction: Int, coeff: Array[Float64, count]
    ) raises InterpolationError -> Float64:
        # A local coordinate or its powers may underflow while the
        # product with a large coefficient is still representable.
        var a = self.axis.knot(i)
        var b = self.axis.knot(i + direction)
        var t = _Wide(abs(x - a)) / _Wide(abs(b - a))
        var result = _Wide(0)
        comptime for j in range(count - d):
            comptime k = count - j - 1
            comptime weight = k * (k - 1) if d == 2 else k if d == 1 else 1
            result = result * t + _Wide(Float64(weight) * coeff[k])
        result.exponent += self.shift
        comptime if d == 1:
            result.fraction *= Float64(direction)
        comptime for _ in range(d):
            result = result / _Wide(self.axis.spacing)
        return _finite_result(result.value())

    def nearest(
        self, x: Float64
    ) raises InterpolationError -> Tuple[Int, Int, Float64]:
        # Return knot, direction towards the other knot, and local distance.
        var i, t = self.axis.locate(x)
        if t <= 0.5:
            return i, 1, t
        var b = self.axis.knot(i + 1)
        return i + 1, -1, (b - x) / (b - self.axis.knot(i))


def _quadratic_slopes(
    y: List[Float64], left: Float64, right: Float64
) -> List[Float64]:
    # The derivative is linear across each interior knot. Eliminating
    # midpoint slopes gives the strictly dominant system (1,6,1).
    var end = len(y) - 1
    var m = List[Float64](length=len(y), fill=0)
    var upper = List[Float64](length=end, fill=0)
    m[0] = left
    m[end] = right
    for i in range(1, end - 1):
        upper[i] = 1 / (6 - upper[i - 1])
        m[i] = (4 * (y[i + 1] - y[i - 1]) - m[i - 1]) * upper[i]
    # Subtract both known contributions before the last division.
    m[end - 1] = (4 * (y[end] - y[end - 2]) - m[end - 2] - right) / (
        6 - upper[end - 2]
    )
    for i in range(end - 2, 0, -1):
        m[i] -= upper[i] * m[i + 1]
    return m^


def _quadratic_edge(y: List[Float64], i: Int, step: Int) -> Float64:
    var a = y[i + step] - y[i]
    var b = y[i + 2 * step] - y[i + step]
    return Float64(step) * (a + 0.5 * (a - b))


struct UniformQuadraticSpline(Copyable, Movable):
    """C1 quadratic interpolation with polynomial breaks at half steps.

    Construction and copies take O(n) time and space. Store scaled
    observations and slopes. Queries use O(1) time and space without
    mutation or retained references.
    """

    var _samples: _Samples
    var _slopes: List[Float64]
    var _left: Optional[Float64]
    var _right: Optional[Float64]

    def __init__(
        out self,
        values: ImmSpan[Float64, _],
        step: Float64 = 1,
        origin: Float64 = 0,
        left_slope: Optional[Float64] = None,
        right_slope: Optional[Float64] = None,
    ) raises InterpolationError:
        """Copy at least three finite observations on a checked uniform grid.

        Supply finite dy/dx at either end or omit for a three-point
        estimate. Reject collapsed grids or loss of input range in
        common scaling. Leave caller storage unchanged even on failure.
        """
        if len(values) < 3:
            raise InterpolationError.invalid_shape
        var axis = _UniformAxis(origin, step, len(values))
        var edges: Array[_Wide, 2] = [
            _boundary[1](left_slope, step),
            _boundary[1](right_slope, step),
        ]
        self._samples = _Samples(axis, values, edges)
        self._left = left_slope
        self._right = right_slope
        ref y = self._samples.y
        var a = self._samples.edge(edges[0]) if left_slope else _quadratic_edge(
            y, 0, 1
        )
        var b = self._samples.edge(
            edges[1]
        ) if right_slope else _quadratic_edge(y, axis.last, -1)
        self._slopes = _quadratic_slopes(y, a, b)

    def _query[d: Int](self, x: Float64) raises InterpolationError -> Float64:
        var i, direction, t = self._samples.nearest(x)
        ref y = self._samples.y
        var a = self._slopes[i]
        if t == 0 and x == self._samples.axis.knot(i):
            comptime if d == 0:
                return self._samples.restore[0](y[i])
            else:
                if i == 0 and self._left:
                    return self._left.value()
                if i == len(y) - 1 and self._right:
                    return self._right.value()
                return self._samples.restore[1](a)
        var j = i + direction
        var delta = Float64(direction) * (y[j] - y[i])
        var mid = 2 * delta - 0.5 * (a + self._slopes[j])
        if t < 1e-40:
            var coeff: Array[Float64, 3] = [
                y[i],
                Float64(direction) * a,
                Float64(direction) * (mid - a),
            ]
            return self._samples.close[d](x, i, direction, coeff)
        comptime if d == 1:
            return self._samples.restore[1]((2 * t).fma(mid - a, a))
        else:
            var slope = t.fma(mid - a, a)
            return self._samples.restore[0](
                (Float64(direction) * t).fma(slope, y[i])
            )

    def value(self, x: Float64) raises InterpolationError -> Float64:
        """Evaluate a finite in-domain x, returning samples exactly at knots.

        Raise arithmetic_failure on nonfinite output.
        """
        return self._query[0](x)

    def derivative(self, x: Float64) raises InterpolationError -> Float64:
        """Return dy/dx in nominal step units on the closed finite domain.

        Return supplied slopes at endpoints. Reject nonfinite results.
        """
        return self._query[1](x)


# Unknowns are (2 * unit-grid slope, unit-grid second derivative).
comptime _Pair = SIMD[.float64, 2]


@fieldwise_init
struct _Block(ImplicitlyCopyable):
    var first: _Pair
    var second: _Pair

    def apply(self, v: _Pair) -> _Pair:
        return self.first * v[0] + self.second * v[1]


def _quintic_data(
    y: List[Float64], left: _Pair, right: _Pair
) raises InterpolationError -> List[_Pair]:
    # Match the third and fourth derivatives at interior knots. The
    # resulting block tridiagonal matrix is symmetric positive definite.
    var n = len(y)
    var z = List[_Pair](length=n, fill=_Pair(0))
    z[0] = left
    z[n - 1] = right
    comptime B = _Block(_Pair(14, 4), _Pair(-4, -1))
    comptime lower = _Block(_Pair(14, -4), _Pair(4, -1))
    var upper = List[_Block](capacity=n - 2)
    var transfer = _Block(_Pair(0), _Pair(0))
    for i in range(1, n - 1):
        # Subtract Bᵀ times the previous transfer from diag(32,6).
        var col = lower.apply(transfer.first)
        var a = 32 - col[0]
        var b = -col[1]
        var c = 6 - lower.apply(transfer.second)[1]
        var det = a * c - b * b
        if not (a > 0 and det > 0):
            raise InterpolationError.arithmetic_failure
        var inverse = _Block(_Pair(c, -b) / det, _Pair(-b, a) / det)
        var u = y[i] - y[i - 1]
        var v = y[i + 1] - y[i]
        var rhs = _Pair(60 * (y[i + 1] - y[i - 1]), 20 * (v - u)) - lower.apply(
            z[i - 1]
        )
        if i == n - 2:
            rhs -= B.apply(right)
        else:
            transfer = _Block(inverse.apply(B.first), inverse.apply(B.second))
            upper.append(transfer)
        z[i] = inverse.apply(rhs)
    for i in range(n - 3, 0, -1):
        z[i] -= upper[i - 1].apply(z[i + 1])
    return z^


def _estimate[d: Int](y: List[Float64], i: Int, step: Int) -> Float64:
    # One-sided differences of the polynomial through the nearest
    # 6+d samples. Subtract the endpoint to annihilate constants exactly.
    var sum = _Compensated()
    comptime if d == 1:
        comptime weights = (360, -450, 400, -225, 72, -10)
        comptime for j in range(6):
            sum.add(Float64(weights[j]) * (y[i + (j + 1) * step] - y[i]))
        return Float64(step) * sum.value() / 60
    else:
        comptime weights = (-4014, 7911, -9490, 7380, -3618, 1019, -126)
        comptime for j in range(7):
            sum.add(Float64(weights[j]) * (y[i + (j + 1) * step] - y[i]))
        return sum.value() / 180


struct UniformQuinticSpline(Copyable, Movable):
    """C4 interpolating quintic with an owned uniform grid.

    O(n) construction work and scratch, O(n) storage and copy cost.
    Queries are read-only and use constant time and scratch.
    """

    var _samples: _Samples
    var _data: List[_Pair]
    var _supplied: Array[Optional[Float64], 4]

    def __init__(
        out self,
        values: ImmSpan[Float64, _],
        step: Float64 = 1,
        origin: Float64 = 0,
        left_slope: Optional[Float64] = None,
        right_slope: Optional[Float64] = None,
        left_second: Optional[Float64] = None,
        right_second: Optional[Float64] = None,
    ) raises InterpolationError:
        """Copy finite observations and optional endpoint derivatives.

        Require at least two values. An omitted first derivative needs
        seven samples and an omitted second derivative needs eight.
        Reject invalid axes, nonfinite data and lost range on scaling.
        No input is changed or retained by reference.
        """
        var n = len(values)
        if (
            n < 2
            or (n < 7 and (not left_slope or not right_slope))
            or (n < 8 and (not left_second or not right_second))
        ):
            raise InterpolationError.invalid_shape
        var axis = _UniformAxis(origin, step, n)
        var edges: Array[_Wide, 4] = [
            _boundary[1](left_slope, step),
            _boundary[1](right_slope, step),
            _boundary[2](left_second, step),
            _boundary[2](right_second, step),
        ]
        self._samples = _Samples(axis, values, edges)
        self._supplied = [left_slope, right_slope, left_second, right_second]
        var ends = Array[_Pair, 2](fill=_Pair(0))
        comptime for side in range(2):
            var i = 0 if side == 0 else n - 1
            comptime sign = 1 - 2 * side
            var slope = self._samples.edge(edges[side]) if self._supplied[
                side
            ] else _estimate[1](self._samples.y, i, sign)
            var second = self._samples.edge(edges[side + 2]) if self._supplied[
                side + 2
            ] else _estimate[2](self._samples.y, i, sign)
            ends[side] = _Pair(2 * slope, second)
        self._data = _quintic_data(self._samples.y, ends[0], ends[1])

    def _query[d: Int](self, x: Float64) raises InterpolationError -> Float64:
        var i, direction, t = self._samples.nearest(x)
        ref y = self._samples.y
        if t == 0 and x == self._samples.axis.knot(i):
            comptime if d == 0:
                return self._samples.restore[0](y[i])
            else:
                if i == 0 or i == len(y) - 1:
                    var index = 2 * (d - 1) + Int(i != 0)
                    if self._supplied[index]:
                        return self._supplied[index].value()
                var v = self._data[i][d - 1]
                comptime if d == 1:
                    v *= 0.5
                return self._samples.restore[d](v)
        var j = i + direction
        if t < 1e-40:
            # Hermite coefficients oriented away from the nearer endpoint.
            var p = Float64(direction) * self._data[i][0] * 0.5
            var q = Float64(direction) * self._data[j][0] * 0.5
            var r = self._data[i][1] * 0.5
            var s = self._data[j][1] * 0.5
            var v = y[j] - y[i]
            var coeff: Array[Float64, 6] = [
                y[i],
                p,
                r,
                10 * v - 6 * p - 4 * q - 3 * r + s,
                -15 * v + 8 * p + 7 * q + 3 * r - 2 * s,
                6 * v - 3 * (p + q) - r + s,
            ]
            return self._samples.close[d](x, i, direction, coeff)
        var u = 1 - t
        # Reuse the factored Hermite basis. The nearest knot is first.
        var result = _constant_term[2, d](y[i], y[j], t, u, Float64(1))
        comptime if d == 1:
            result *= Float64(direction)
        comptime for k in range(1, 3):
            var a = _basis[2, k, d](t, u) * self._data[i][k - 1]
            var b = _basis[2, k, d](u, t) * self._data[j][k - 1]
            comptime for _ in range(max(k - d, 0)):
                a *= t
                b *= u
            comptime if (k + d) % 2:
                a -= b
            else:
                a += b
            comptime if k == 1:
                a *= 0.5
            comptime if (k + d) % 2:
                a *= Float64(direction)
            result += a
        return self._samples.restore[d](result)

    def value(self, x: Float64) raises InterpolationError -> Float64:
        """Interpolate a finite point of the closed domain. Preserve knots.

        Raise arithmetic_failure on nonfinite output.
        """
        return self._query[0](x)

    def derivative[
        d: Int = 1
    ](self, x: Float64) raises InterpolationError -> Float64:
        """Return derivative one or two in nominal step units.

        Check the closed domain. Preserve supplied endpoint data and
        raise arithmetic_failure on nonfinite output.
        """
        comptime assert (
            d == 1 or d == 2
        ), "quintic derivative must be one or two"
        return self._query[d](x)
