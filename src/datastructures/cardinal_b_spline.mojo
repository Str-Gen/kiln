"""Centered unit-knot B-splines with midpoint values at jumps."""

from std.collections import Array, ImmSpan
from std.math import isfinite
from ._special import SpecialFunctionError, _special_values


def _positive_basis[
    n: Int, d: Int, w: Int
](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # x is nonnegative, finite and no larger than the support radius.
    comptime V = SIMD[.float64, w]
    comptime if n == 0:
        comptime if d == 1:
            return V(0)
        else:
            return x.eq(0.5).select(V(0.5), V(1))
    elif n == 1:
        comptime if d == 0:
            return 1 - x
        else:
            return x.eq(1).select(V(-0.5), V(-1))
    elif n == 2:
        # Keep the linear derivative near zero even for subnormals.
        comptime if d == 0:
            var u = 1.5 - x
            return x.lt(0.5).select(0.75 - x * x, 0.5 * u * u)
        elif d == 1:
            return x.lt(0.5).select(-2 * x, x - 1.5)
        else:
            var outer = x.eq(1.5).select(V(0.5), V(1))
            var inner = x.eq(0.5).select(V(-0.5), V(-2))
            return x.le(0.5).select(inner, outer)
    else:
        # Row j has entries B_j(x + k - (n-j)/2). Starting with
        # tents avoids a discontinuous box seed at rounded half-knots.
        var row = Array[V, n](fill=V(0))
        for k in range(n):
            var u = x + Float64(2 * k - n + 1) * 0.5
            var y = 1 - abs(u)
            row[k] = y.gt(0).select(y, V(0))
        var edge = Float64(n + 1) * 0.5 - x
        for j in range(2, n - d + 1):
            for k in range(n - j + 1):
                var b = edge - Float64(k)
                var a = Float64(j + 1) - b
                row[k] = (b * row[k] + a * row[k + 1]) / Float64(j)
        comptime if d == 0:
            return row[0]
        elif d == 1:
            return row[1] - row[0]
        else:
            return (row[0] - row[1]) + (row[2] - row[1])


def _cardinal[
    n: Int, d: Int, w: Int
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> SIMD[
    .float64, w
]:
    comptime assert 0 <= n <= 64, "spline degree must be in 0...64"
    comptime assert 0 <= d <= 2 and (
        d <= n or d == 1
    ), "invalid spline derivative"
    comptime V = SIMD[.float64, w]
    var t = abs(x)
    var valid = isfinite(x)
    comptime if n == 0 and d == 1:
        valid &= t.ne(0.5)
    if not valid.reduce_and():
        for i in range(w):
            if not isfinite(x[i]):
                raise SpecialFunctionError.nonfinite_argument(base + i)
            if not valid[i]:
                raise SpecialFunctionError.domain(base + i)
    var inside = t.le(Float64(n + 1) * 0.5)
    if not inside.reduce_or():
        return V(0)
    var y = _positive_basis[n, d, w](inside.select(t, V(0)))
    comptime if d == 1:
        y = x.eq(0).select(V(0), x.lt(0).select(-y, y))
    return inside.select(y, V(0))


def cardinal_b_spline[
    degree: Int, derivative: Int = 0
](x: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate the centered degree 0...64 cardinal basis at finite x.

    Select value (0), first (1) or second (2, degree >= 2). Use the
    mean of one-sided values at jumps. The box derivative is undefined
    at ±1/2 and raises domain(0). O(1+degree²) time, O(1+degree) space.
    """
    return _cardinal[degree, derivative, 1](x, 0)


def cardinal_b_spline_many[
    degree: Int, derivative: Int = 0, width: Int = 1
](x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Evaluate each borrowed input into a new list, empty for empty.

    Same conventions as cardinal_b_spline, reporting the first failing
    index. Width 1, 2, 4 or 8. O(1+len(x)*(1+degree²)) work and
    O(width*(1+degree)) scratch. No mutation or retained references.
    """
    return _special_values[width](x, _cardinal[degree, derivative, width])
