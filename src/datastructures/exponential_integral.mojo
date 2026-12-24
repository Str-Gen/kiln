"""Real Ei and generalized exponential integrals on the positive axis."""

from std.collections import Array, ImmSpan
from std.math import abs, exp, isfinite, log
from ._special import (
    SpecialFunctionError,
    _four_way,
    _special_values,
)


comptime _EULER = Float64(0.57721566490153286060651209)
comptime _ROOT = Float64(0.3725074107813666)


def _coefficients[n: Int]() -> Array[Float64, n]:
    var a = Array[Float64, n](fill=0)
    var factorial = Float64(1)
    for k in range(n):
        factorial *= Float64(k + 1)
        a[k] = 1 / (factorial * Float64(k + 1))
    return a^


def _root_series() -> Array[Float64, 24]:
    # Expand Ei at its positive zero r. For h=x-r the derivative
    # satisfies (r+h)Ei'(r+h)=exp(r)exp(h). Integrate term by term.
    var a = Array[Float64, 24](fill=0)
    var term = Float64(1.45136923488338105028)
    var d = Float64(0)
    for k in range(24):
        d = (term - d) / _ROOT
        a[k] = d / Float64(k + 1)
        term /= Float64(k + 1)
    return a^


def _asymptotic() -> Array[Float64, 40]:
    var c = Array[Float64, 40](fill=1)
    for j in range(1, 40):
        c[j] = c[j - 1] * Float64(j)
    return c^


def _positive_ei[w: Int](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var delta = (x - _ROOT) - Float64(1.31401834143860282e-17)
    var close = abs(delta).le(0.0625)
    var tail = x.ge(40)
    var result = V(0)
    if close.reduce_or():
        var z = close.select(delta, V(0))
        result = z * _four_way[24, _root_series(), w](z)
    var ordinary = ~close & ~tail
    if ordinary.reduce_or():
        var t = ordinary.select(x, V(1))
        var z = t.lt(1e-18).select(V(0), t)
        var p: V
        if z.le(1).reduce_and():
            p = _four_way[20, _coefficients[20](), w](z)
        else:
            p = _four_way[116, _coefficients[116](), w](z)
        result = ordinary.select(t.fma(p, log(t) + _EULER), result)
    if tail.reduce_or():
        # Include the 40 terms up to 39!/x^39. Scaling by x
        # between the half exponentials postpones overflow.
        var u = min(tail.select(x, V(40)), V(717))
        var f = exp(0.5 * u)
        var r = V(1) / u
        var a = _four_way[40, _asymptotic(), w](r)
        result = tail.select((f * (a * r)) * f, result)
    return result


def _length[n: Int]() -> Int:
    # Bound the tail of the convergents at the smallest x this
    # branch sees. D_i >= x+n+i and increases with x. After k
    # steps the remaining differences sum to at most
    # (k+1)/(x+n-1) times the current difference.
    var b = Float64(n + Int(n <= 32))
    var den = b
    var delta = Float64(1)
    for k in range(1, 119):
        var t = Float64(k * (n + k - 1)) / den
        den = (b + Float64(2 * k)) - t
        delta *= t / den
        if delta * Float64(k + 1) < 1e-16 * (b - 1):
            # Denominator degree k+1, pad to four independent chains.
            return 4 * ((k + 5) // 4)
    return 0


def _poly[n: Int, size: Int, numerator: Bool]() -> Array[Float64, size]:
    # Divide both polynomials at level i by n(n+1)...(n+i).
    # If C_i denotes either one, update the difference by
    # (x*C_(i-1)+i*(C_(i-1)-C_(i-2)))/(n+i). Keep all
    # coefficients nonnegative. Descend so j-1 is still old.
    var c = Array[Float64, size](fill=0)
    var d = Array[Float64, size](fill=0)
    var first = 0 if numerator else 1
    c[0] = Float64(0 if numerator else 1)
    d[first] = Float64(1) / Float64(n)
    c[first] = d[first]
    for i in range(1, size - 1):
        for j in range(i + 1, -1, -1):
            var v = Float64(0) if j == 0 else c[j - 1]
            d[j] = (v + Float64(i) * d[j]) / Float64(n + i)
            c[j] += d[j]
    return c^


def _fraction[n: Int, w: Int](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    comptime size = _length[n]()
    comptime assert 4 <= size <= 120, "fraction length bound"
    comptime p = _poly[n, size, True]()
    comptime q = _poly[n, size, False]()
    var t = x.lt(1e-18).select(V(0), x)
    var f = exp(-0.5 * x)
    var y = _four_way[size, p, w](t) / _four_way[size, q, w](t)
    return (f * y) * f


def _attenuation[n: Int, w: Int](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    comptime if n == 0:
        var f = exp(-0.5 * x)
        return (f / x) * f
    elif n > 32:
        var y = _fraction[n, w](x)
        return x.eq(0).select(V(1) / Float64(n - 1), y)
    else:
        var low = x.le(1)
        var y = V(0)
        if low.reduce_or():
            var t = low.select(x, V(1))
            var z = t.eq(0).select(V(1), t)
            var p = _four_way[20, _coefficients[20](), w](
                t.lt(1e-18).select(V(0), -t)
            )
            y = t.fma(p, -log(z) - _EULER)
            comptime if n > 1:
                var weight = exp(-t)
                for k in range(1, n):
                    y = (-t).fma(y, weight) / Float64(k)
        if not low.reduce_and():
            var q = _fraction[n, w](low.select(V(64), x))
            y = low.select(y, q)
        return y


def _expint[
    w: Int, principal: Bool, n: Int
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> SIMD[
    .float64, w
]:
    comptime assert 0 <= n <= 4294967295, "invalid exponential integral order"
    comptime V = SIMD[.float64, w]
    var finite = isfinite(x)
    var valid = finite
    var result = V(0)
    comptime if principal:
        valid &= x.ne(0)
        var positive = valid & x.gt(0)
        var negative = valid & x.lt(0)
        if positive.reduce_or():
            result = _positive_ei[w](positive.select(x, V(1)))
        if negative.reduce_or():
            var y = min(negative.select(-x, V(1)), V(750))
            result = negative.select(-_attenuation[1, w](y), result)
    else:
        valid &= x.gt(0) if n < 2 else x.ge(0)
        result = _attenuation[n, w](min(valid.select(x, V(1)), V(750)))
    if not (valid & isfinite(result)).reduce_and():
        for i in range(w):
            if not finite[i]:
                raise SpecialFunctionError.nonfinite_argument(base + i)
            if not valid[i]:
                if x[i] == 0:
                    raise SpecialFunctionError.pole(base + i)
                raise SpecialFunctionError.domain(base + i)
            if not isfinite(result[i]):
                raise SpecialFunctionError.overflow(base + i)
    return result


def expint_ei(x: Float64) raises SpecialFunctionError -> Float64:
    """Real exponential integral Ei(x), with a principal value for x>0.

    Require finite nonzero x. Report a pole at zero, overflow for a
    result outside Float64. Negative tails may give -0. Bounded
    work and space, no mutation.
    """
    return _expint[1, True, 1](x, 0)


def expint_n[order: Int](x: Float64) raises SpecialFunctionError -> Float64:
    """Integrate exp(-xt)/t^order over t in [1,infinity).

    Order in [0,2^32-1], finite x>=0. At zero return 1/(order-1) for
    order>=2 and raise pole otherwise. Report overflow for results
    outside Float64. Underflow may yield zero. No mutation. At most
    31 recurrence steps or two degree-119 polynomials, constant space.
    """
    return _expint[1, False, order](x, 0)


def expint_ei_many[
    width: Int = 1
](values: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply expint_ei in order using width 1, 2, 4 or 8.

    Empty gives an empty list. Borrow without mutation or retention.
    Return owned output or raise at the first failing index. O(n+1)
    work and output space, O(width) temporaries.
    """
    return _special_values[width](values, _expint[width, True, 1])


def expint_n_many[
    order: Int, width: Int = 1
](values: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply expint_n[order] with the same batch contract, costs and
    first-error rule as expint_ei_many. Empty gives an empty list.
    """
    return _special_values[width](values, _expint[width, False, order])
