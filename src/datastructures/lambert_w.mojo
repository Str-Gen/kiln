"""Real branches of the inverse of w exp(w)."""

from std.collections import Array, ImmSpan
from std.math import abs, isfinite, log, sqrt
from ._special import (
    SpecialFunctionError,
    _four_way,
    _special_values,
)


comptime _CUT = Float64(-0.3678794411714423215955237701614609)


def _coefficients() -> Array[Float64, 36]:
    # Write u=1+W and p=+/-sqrt(2*(1+e*x)). Then
    # (1-p^2/2)*u*u'=p*(1-u). Match p^k in this equation with
    # u(0)=0, u'(0)=1. Entry k-1 is the coefficient of p^k.
    var a = Array[Float64, 36](fill=0)
    a[0] = 1
    for k in range(2, 37):
        var left = Float64(0)
        var right = Float64(0)
        for j in range(1, k - 1):
            left += a[j - 1] * a[k - j - 2]
            right += a[j] * a[k - j - 1]
        a[k - 1] = (Float64(k - 1) * 0.25 * left - a[k - 2]) / Float64(
            k + 1
        ) - 0.5 * right
    return a^


def _branch_point[
    w: Int, lower: Bool
](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    # The nearest Float64 to -1/e is just outside the exact domain.
    # Use it as the endpoint. Use both limbs of e at its neighbors.
    var t = x.fma(V(Float64(2.718281828459045)), V(1))
    t = x.fma(V(Float64(1.445646891729250158e-16)), t)
    var p = sqrt(max(V(0), 2 * t))
    comptime if lower:
        p = -p
    comptime c = _coefficients()
    return p.fma(_four_way[36, c, w](p), V(-1))


def _large[w: Int, lower: Bool](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # Let sign be -1 on W-1 and +1 on W0. Solve for m=|W| using
    # m+sign*log(m)=sign*log(|x|). The iterates remain positive
    # without forming exp(W), even for the last subnormal on W-1.
    comptime sign = Float64(-1 if lower else 1)
    var target = sign * log(abs(x))
    var l = log(target)
    var m = target - sign * l
    comptime if lower:
        m += 0.4375
    else:
        m += l / (1 + target)
    for _ in range(3):
        var g = (m - target) + sign * log(m)
        var d = m + sign
        m -= (g * m * d) / (d * d + (0.5 * sign) * g)
    return sign * m


def _mapped_series() -> Array[Float64, 52]:
    # Let z=(sqrt(1+e*x)-1)/(sqrt(1+e*x)+1). Then
    # x=4*z/(e*(1-z)^2). For w=W0(x),
    # z*(1-z)*(1+w)*dw/dz=(1+z)*w. Match each degree.
    var a = Array[Float64, 52](fill=0)
    a[0] = Float64(1.47151776468576928638)
    var last = Float64(0)
    for k in range(2, 53):
        var c = Float64(0)
        for j in range(1, k):
            c += a[j - 1] * a[k - j - 1]
        a[k - 1] = (
            Float64(k) / Float64(k - 1) * (a[k - 2] - 0.5 * c) + 0.5 * last
        )
        last = c
    return a^


def _direct[w: Int](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # On (-0.32,2) the mapped coordinate satisfies |z|<0.47.
    comptime V = SIMD[.float64, w]
    comptime c = _mapped_series()
    var tiny = abs(x).lt(5e-17)
    var t = tiny.select(V(0), x)
    var e = V(Float64(2.718281828459045))
    # Rationalize the numerator. Expand (1+sqrt(1+e*t))^2
    # to avoid squaring an already rounded sum.
    var d = sqrt(t.fma(e, V(1)))
    var z = (t * e) / (2 * d + t.fma(e, V(2)))
    return tiny.select(x, z * _four_way[52, c, w](z))


def _real_w[
    w: Int, lower: Bool
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> SIMD[
    .float64, w
]:
    comptime V = SIMD[.float64, w]
    var valid = isfinite(x) & x.ge(_CUT)
    comptime if lower:
        valid &= x.lt(0)
    if not valid.reduce_and():
        for i in range(w):
            if not isfinite(x[i]):
                raise SpecialFunctionError.nonfinite_argument(base + i)
            comptime if lower:
                if x[i] == 0:
                    raise SpecialFunctionError.pole(base + i)
            if not valid[i]:
                raise SpecialFunctionError.domain(base + i)
    var near = x.le(-0.32)
    var answer = V(0)
    if near.reduce_or():
        answer = _branch_point[w, lower](near.select(x, V(_CUT)))
        if near.reduce_and():
            return answer
    comptime if lower:
        var other = _large[w, True](near.select(V(-0.125), x))
        return near.select(answer, other)
    else:
        var direct = ~near & x.lt(2)
        var large = x.ge(2)
        if direct.reduce_or():
            var y = _direct[w](direct.select(x, V(0)))
            answer = direct.select(y, answer)
        if large.reduce_or():
            var z = _large[w, False](large.select(x, V(2)))
            answer = large.select(z, answer)
        return answer


def lambert_w0(x: Float64) raises SpecialFunctionError -> Float64:
    """Return the root w>=-1 of w exp(w)=x, preserving signed zero.

    Require finite x at least the nearest Float64 to -1/e. That
    endpoint returns -1. O(1) work and space, no mutation.
    """
    return _real_w[1, False](x, 0)


def lambert_wm1(x: Float64) raises SpecialFunctionError -> Float64:
    """Return the root w<=-1 of w exp(w)=x.

    Require finite x from the rounded -1/e (return -1) to zero
    exclusive. Zero is a pole. O(1) work and space, no mutation.
    """
    return _real_w[1, True](x, 0)


def lambert_w0_many[
    width: Int = 1
](x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply lambert_w0 in order using width 1, 2, 4 or 8.

    Borrow without mutation or retention. Empty gives an empty list.
    Report the first failing index. O(n+1) work and owned output,
    O(width) temporary values.
    """
    return _special_values[width](x, _real_w[width, False])


def lambert_wm1_many[
    width: Int = 1
](x: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply lambert_wm1 in order with the same batch contract as
    lambert_w0_many, including the empty span and first error rules.
    """
    return _special_values[width](x, _real_w[width, True])
