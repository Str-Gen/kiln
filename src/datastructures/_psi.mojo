"""Recurrence and reflection for derivatives of log|Gamma|."""

from std.collections import Array, ImmSpan
from std.math import copysign, cos, floor, frexp, inf, isfinite, log, pi, sin
from ._binary_scale import _rescale
from ._float_pair import _FloatPair
from ._special import (
    SpecialFunctionError,
    _bernoulli,
    _check_real,
    _real_domain,
    _special_values,
)
from .series_sum import SeriesAccumulator


def _factorial_float(n: Int) -> Float64:
    var result = Float64(1)
    for k in range(2, n + 1):
        result *= Float64(k)
    return result


def _em[m: Int, k: Int]() -> Float64:
    # B_2k times binomial(m+2k-1,2k) for a normalized positive
    # derivative. For order zero integrate the reciprocal first.
    comptime if m == 0:
        return -_bernoulli[k]() / Float64(2 * k)
    else:
        var c = 1
        for i in range(1, 2 * k + 1):
            c = c * (m - 1 + i) // i
        return _bernoulli[k]() * Float64(c)


def _cot_coefficients[m: Int]() -> Array[Float64, m + 2]:
    # q=pi cot(pi x), q'=-(q^2+pi^2). Generate the coefficients
    # of (-1)^m q^(m) in powers of q. All terms have the same parity.
    var p = Array[Float64, m + 2](fill=0)
    p[1] = 1
    for degree in range(1, m + 1):
        var next = Array[Float64, m + 2](fill=0)
        for k in range(1, degree + 1):
            var c = Float64(k) * p[k]
            next[k - 1] += c * Float64(pi) * Float64(pi)
            next[k + 1] += c
        p = next^
    return p^


def _reflect[
    m: Int, w: Int
](x: SIMD[.float64, w], positive: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    # Reduce before multiplying by pi. Taking the fractional part
    # of |x| preserves the small residual even at the first pole.
    var a = abs(x)
    var f = a - floor(a)
    var r = f.gt(0.5).select(V(1) - f, -f)
    var near = abs(r).le(0.25)
    var angle = Float64(pi) * near.select(abs(r), V(0.5) - abs(r))
    var s = sin(angle)
    var c = cos(angle)
    var q = copysign(Float64(pi) * near.select(c, s) / near.select(s, c), r)
    comptime if m == 0:
        return positive - q
    elif m == 1:
        return q.fma(q, V(Float64(pi) * Float64(pi)) - positive)
    else:
        comptime coefficients = _cot_coefficients[m]()
        comptime lead = coefficients[m + 1]
        var y = V(lead)
        var square = q * q
        comptime for j in range((m + 1) // 2):
            comptime c_j = coefficients[m - 1 - 2 * j]
            y = y.fma(square, V(c_j))
        comptime if m % 2:
            return y - positive
        else:
            return positive - y * q


def _power[n: Int, w: Int](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime if n == 1:
        return x
    else:
        var h = _power[n // 2, w](x)
        comptime if n % 2 == 0:
            return h * h
        else:
            return h * h * x


def _asymptotic[m: Int, w: Int](z: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var inv = V(1) / z
    var u = inv * inv
    comptime lead = _em[m, 10]()
    var poly = V(lead)
    comptime for k in range(9, 0, -1):
        comptime c = _em[m, k]()
        poly = poly.fma(u, V(c))
    comptime if m == 0:
        return poly.fma(u, log(z) - 0.5 * inv)
    else:
        var scale = poly.fma(u, inv.fma(V(Float64(m) * 0.5), V(1)))
        # Split the exponent before scaling. If either half itself
        # underflows, their product is below binary64 even after the
        # factorial. Only the last multiplication can matter there.
        comptime fact = _factorial_float(m - 1)
        var magnitude = scale * fact
        comptime if m == 1:
            return magnitude * inv
        else:
            var h = _power[m // 2, w](inv)
            comptime if m % 2:
                return (magnitude * h) * (h * inv)
            else:
                return (magnitude * h) * h


def _taylor_psi[m: Int, k: Int]() -> Float64:
    # Taylor coefficients about 9/2. For n>=2, evaluate the sum of
    # (9/2+j)^(-n) with 32 terms and a power-sum tail at 73/2.
    comptime n = m + k + 1
    comptime if n == 1:
        # -EulerGamma - 2*log(2) + 2*(1 + 1/3 + 1/5 + 1/7)
        return Float64(1.38887092635952890151)
    else:
        var inv = Float64(1) / 36.5
        var q = _em[n - 1, 10]()
        comptime for i in range(9, 0, -1):
            q = q * (inv * inv) + _em[n - 1, i]()
        var v = (1 + Float64(n - 1) * inv * 0.5 + q * (inv * inv)) / Float64(
            n - 1
        )
        for _ in range(n - 1):
            v *= inv
        for j in range(31, -1, -1):
            var a = Float64(1) / (4.5 + Float64(j))
            var p = Float64(1)
            for _ in range(n):
                p *= a
            v += p
        comptime if m == 1:
            v *= Float64(k + 1)
        return v if n % 2 == 0 else -v


def _positive_small[
    m: Int, P: SeriesAccumulator, w: Int
](z: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # z in (0,4]. Advance to [4,5) by at most four steps.
    comptime V = SIMD[.float64, w]
    var t = (z - floor(z)) - 0.5
    var u = t * t
    comptime a18 = _taylor_psi[m, 18]()
    var even = V(a18)
    comptime a19 = _taylor_psi[m, 19]()
    var odd = V(a19)
    comptime for i in range(8, -1, -1):
        comptime a0 = _taylor_psi[m, 2 * i]()
        even = even.fma(u, V(a0))
        comptime a1 = _taylor_psi[m, 2 * i + 1]()
        odd = odd.fma(u, V(a1))
    var tail = odd.fma(t, even)
    var a = _power[m + 1, w](V(1) / z)
    var b = _power[m + 1, w](V(1) / (z + 1))
    var c = _power[m + 1, w](V(1) / (z + 2))
    var d = _power[m + 1, w](V(1) / (z + 3))
    var lo = z.lt(4).select(a, V(0)) + z.lt(3).select(b, V(0))
    var hi = z.lt(2).select(c, V(0)) + z.lt(1).select(d, V(0))
    var (total, carry) = P.add[w](isfinite(lo).select(lo, V(0)), V(0), hi)
    total = isfinite(lo).select(total, lo)
    comptime if m == 0:
        return (tail - total) - carry
    else:
        return (tail + total) + carry


def _pair[m: Int, w: Int](z: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # Two positive recurrence terms share the product z*(z+1).
    # At orders 0 and 1 the numerators are 2*z+1 and 2*z*(z+1)+1.
    # Avoid squaring a small denominator before the division.
    comptime V = SIMD[.float64, w]
    comptime if m < 2:
        var product = z.fma(z, z)
        var inverse = V(1) / product
        comptime if m == 0:
            return (z + z + 1) * inverse
        else:
            return ((product + product + 1) * inverse) * inverse
    else:
        return _power[m + 1, w](V(1) / z) + _power[m + 1, w](V(1) / (z + 1))


def _positive[
    m: Int, P: SeriesAccumulator, w: Int
](var z: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    comptime if m < 2:
        if z.le(4).reduce_and():
            return _positive_small[m, P, w](z)
    comptime limit = Float64(8 if m < 2 else 8 + (4 * m + 4) // 5)
    comptime factor = _factorial_float(m)
    var total = V(0)
    var correction = V(0)
    var overflow = SIMD[.bool, w](fill=False)
    var small = z.lt(limit)
    while small.reduce_or():
        # Advancing up to seven extra steps is safe. Every active
        # argument stays positive and ends in the asymptotic range.
        var lo = _pair[m, w](z) + _pair[m, w](z + 2)
        var hi = _pair[m, w](z + 4) + _pair[m, w](z + 6)
        var part = lo + hi
        var term = small.select(part * factor, V(0))
        # A divergent pole term is an overflow for this order.
        # Keep a nonfinite value out of the user's accumulator.
        overflow |= ~isfinite(term)
        var (next, carry) = P.add[w](
            total, correction, overflow.select(V(0), term)
        )
        total = next
        correction = carry
        z = small.select(z + 8, z)
        small = z.lt(limit)
    total = overflow.select(V(inf[.float64]()), total)
    var tail = _asymptotic[m, w](z)
    comptime if m == 0:
        return (tail - total) - correction
    elif m % 2:
        return (total + tail) + correction
    else:
        return -((total + tail) + correction)


def _pole_term[m: Int](x: Float64) -> Float64:
    # Within a few ulps of overflow only m! / (-x)^(m+1) affects
    # rounding. A direct reciprocal power can cross the boundary.
    # Retain the residue of every normalized product and refine
    # the quotient before restoring the exponent.
    comptime if m == 0:
        return -1 / x
    else:
        comptime fact = _factorial_float(m)
        var parts = frexp(-x)
        var f = _FloatPair(parts[0])
        var power = f
        for _ in range(m):
            power = power * f
        var q = _FloatPair(fact) / power
        return _rescale(q.hi, -Int(parts[1]) * (m + 1))


def _checked_psi[
    m: Int, w: Int
](
    x: SIMD[.float64, w],
    valid: SIMD[.bool, w],
    var value: SIMD[.float64, w],
    base: Int,
) raises SpecialFunctionError -> SIMD[.float64, w]:
    if (valid & abs(value).lt(1e300)).reduce_and():
        return value
    for j in range(w):
        if valid[j] and abs(x[j]) < 1e-16 and not (abs(value[j]) < 1e300):
            value[j] = _pole_term[m](x[j])
    _check_real[w](x, valid, value, base)
    return value


def _psi[
    m: Int, P: SeriesAccumulator, w: Int
](x: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> SIMD[
    .float64, w
]:
    comptime assert 0 <= m <= 16, "polygamma order must be 0 through 16"
    comptime V = SIMD[.float64, w]
    if x.gt(0).reduce_and():
        var answer = _positive[m, P, w](x)
        return _checked_psi[m, w](x, isfinite(x), answer, base)
    var valid = _real_domain[w](x)
    var z = valid.select(x, V(1))
    var negative = z.lt(0)
    var value = _positive[m, P, w](negative.select(V(1) - z, z))
    if negative.reduce_or():
        var reflected = _reflect[m, w](negative.select(z, V(-0.5)), value)
        value = negative.select(reflected, value)
    return _checked_psi[m, w](x, valid, value, base)


def _psi_many[
    m: Int, w: Int, P: SeriesAccumulator
](xs: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    return _special_values[w](xs, _psi[m, P, w])
