"""Uniform interpolating splines with endpoint derivative constraints."""

from std.collections import Array, ImmSpan
from std.math import frexp, isfinite
from ._binary_scale import _Wide, _rescale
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
        if t == 0:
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
