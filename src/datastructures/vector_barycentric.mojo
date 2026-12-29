"""Vector Floater-Hormann interpolation with shared local weights."""

from std.collections import Array, ImmSpan
from std.math import isfinite
from ._binary_scale import _Wide
from .bounds import lower_bound
from .interpolation import (
    InterpolationError,
    _Weight,
    _ScaledSum,
    _barycentric_axis,
    _barycentric_denominator,
    _check_domain,
    _finite_result,
    _local_weights,
)
from .parametric import CurvePoints, _PointSpan, _copy_points


def _add(mut acc: _ScaledSum, term: _Wide):
    if term.fraction != 0:
        acc.add(term.fraction, term.exponent)


def _sum(acc: _ScaledSum) -> _Wide:
    return _Wide(acc.terms.value(), acc.exponent)


def _difference(a: Float64, b: Float64) -> _Wide:
    var v = a - b
    if isfinite(v):
        return _Wide(v)
    return _Wide(0.5 * a - 0.5 * b, 1)


struct VectorBarycentricRational[dimension: Int](Copyable, Movable, Sized):
    """Own n points of dimension m > 0 and one degree-d weight table.

    Construction uses O(n*(m+d)) time and O(n*m) space. Copies use
    O(n*m) time and space. Queries retain no borrows and return owned
    coordinates with O(n*m) worst-case work and O(m) scratch.
    """

    comptime Point = Array[Float64, Self.dimension]
    var _x: List[Float64]
    var _points: List[Self.Point]
    var _weights: List[_Weight]
    var _degree: Int

    def __init__(
        out self,
        times: ImmSpan[Float64, _],
        points: Some[CurvePoints],
        degree: Int,
    ) raises InterpolationError:
        """Copy equal nonempty inputs and read each point once in order.

        Require increasing finite times of finite total width, finite
        coordinates and 0 <= degree < n, at most Int.max // 4096.
        No mutation on success or error.
        """
        self._x = _barycentric_axis(times, len(points), degree)
        self._points = _copy_points[Self.dimension](points, 1)
        self._weights = _local_weights(self._x, degree)
        self._degree = degree

    def __init__(
        out self,
        times: ImmSpan[Float64, _],
        points: ImmSpan[Self.Point, _],
        degree: Int,
    ) raises InterpolationError:
        """Copy a span of fixed-size points with the same checks."""
        self = Self(times, _PointSpan(points), degree)

    def __len__(self) -> Int:
        """Return the sample count in O(1)."""
        return len(self._x)

    def _scaled[
        prime: Bool
    ](self, t: Float64, p: Int) raises InterpolationError -> Self.Point:
        comptime Sums = Array[_ScaledSum, Self.dimension]
        var den = _ScaledSum()
        var change = _ScaledSum()
        var top = Sums(fill_with=lambda (i: Int): _ScaledSum())
        var diff = Sums(fill_with=lambda (i: Int): _ScaledSum())
        var h = _Wide(t - self._x[p])
        for i in range(len(self)):
            var w = self._weights[i]
            var term = _Wide(-w.fraction if i % 2 else w.fraction, w.exponent)
            var distance = _Wide(t - self._x[i])
            comptime if prime:
                # Multiply both sums by t-x[p]. The p-th basis term
                # is then constant, including at the removable pole.
                if i == p:
                    _add(den, term)
                    continue
                var factor = term / distance
                var q = factor * h
                var dq = factor * (_Wide(self._x[p] - self._x[i]) / distance)
                _add(den, q)
                _add(change, dq)
                for k in range(Self.dimension):
                    var y = _difference(self._points[i][k], self._points[p][k])
                    _add(top[k], q * y)
                    _add(diff[k], dq * y)
            else:
                var q = term / distance
                _add(den, q)
                for k in range(Self.dimension):
                    _add(top[k], q * _Wide(self._points[i][k]))
        var total = _barycentric_denominator(
            den.terms.value(), den.magnitude, self._degree
        )
        var divisor = _Wide(total, den.exponent)
        var point = Self.Point(fill=0)
        for k in range(Self.dimension):
            var v = _sum(top[k]) / divisor
            comptime if prime:
                var correction = v * _sum(change)
                correction.fraction = -correction.fraction
                v = (_sum(diff[k]) + correction) / divisor
            point[k] = _finite_result(v.value())
        return point^

    def _query[
        prime: Bool
    ](self, t: Float64) raises InterpolationError -> Self.Point:
        _check_domain(t, self._x[0], self._x[len(self) - 1])
        var p = lower_bound(Span(self._x), t)
        comptime if not prime:
            if self._x[p] == t:
                return self._points[p].copy()
        if p and t - self._x[p - 1] < self._x[p] - t:
            p -= 1
        return self._scaled[prime](t, p)

    def value(self, t: Float64) raises InterpolationError -> Self.Point:
        """Return the interpolated point for finite t in the closed interval.

        Preserve knots exactly. Report ill_conditioned on near cancellation
        of the denominator and arithmetic_failure on nonfinite output.
        """
        return self._query[False](t)

    def tangent(self, t: Float64) raises InterpolationError -> Self.Point:
        """Return the coordinate derivatives, including at the knots.

        Same domain and errors as value. A singleton has zero tangent.
        """
        return self._query[True](t)
