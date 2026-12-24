"""Half-cell reduction and removable limits for sine-based kernels."""

from std.collections import Array
from std.math import abs, copysign, floor, pi, round, sin
from ._special import _four_way


@inline(.always)
def _pi_part[
    w: Int
](x: SIMD[.float64, w]) -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
    # x=n+r with integer n and |r|<=1/2. Even for huge finite x
    # the parity of n is available without narrowing it to an Int.
    comptime V = SIMD[.float64, w]
    var n = round(x)
    var half = n * 0.5
    var sign = half.eq(floor(half)).select(V(1), V(-1))
    return x - n, sign


def _sinc_series[cosine: Bool = False]() -> Array[Float64, 12]:
    # Coefficients in z^2 for cos(z) or sin(z)/z.
    var a = Array[Float64, 12](fill=1)
    for k in range(1, 12):
        var m = 2 * k + Int(not cosine)
        a[k] = -a[k - 1] / Float64(m * (m - 1))
    return a^


def _prime_series() -> Array[Float64, 12]:
    # sinc'(x)/x as a polynomial in (pi*x)^2.
    var a = Array[Float64, 12](fill=0)
    var term = Float64(1)
    for k in range(1, 13):
        term /= -Float64((2 * k) * (2 * k + 1))
        a[k - 1] = term * Float64(2 * k) * Float64(pi) * Float64(pi)
    return a^


@inline(.always)
def _half_cell[
    w: Int
](r: SIMD[.float64, w]) -> Tuple[
    SIMD[.float64, w], SIMD[.float64, w], SIMD[.float64, w]
]:
    # |r|<=1/2. Evaluate both series within pi/4, interchanging
    # sine and cosine around a quarter cell. Exact zero cosine
    # at half-integers is important for derivatives far from zero.
    comptime V = SIMD[.float64, w]
    var a = abs(r)
    var swap = a.gt(0.25)
    var z = Float64(pi) * swap.select(V(0.5) - a, a)
    var safe = abs(z).lt(1e-18).select(V(0), z)
    var t = safe * safe
    var ratio = _four_way[12, _sinc_series(), w](t)
    var c = _four_way[12, _sinc_series[True](), w](t)
    var s = z * ratio
    return copysign(swap.select(c, s), r), swap.select(s, c), ratio


@inline(.always)
def _cardinal[
    w: Int, prime: Bool
](
    x: SIMD[.float64, w],
    s: SIMD[.float64, w],
    c: SIMD[.float64, w],
    local: SIMD[.float64, w],
) -> SIMD[.float64, w]:
    # s=sin(pi*x)/pi. For |x|<=1/4 the local ratio is already
    # sinc(x). Use its analytic derivative to avoid cancellation.
    comptime V = SIMD[.float64, w]
    var central = abs(x).le(0.25)
    var d = central.select(V(1), x)
    var y = s / d
    comptime if prime:
        var small = central.select(x, V(0))
        var z = Float64(pi) * abs(small).lt(1e-18).select(V(0), small)
        var p = _four_way[12, _prime_series(), w](z * z)
        return central.select(small * p, (c - y) / d)
    else:
        return central.select(local, y)


@inline(.always)
def _radian_ratio[w: Int](x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var small = abs(x).le(0.7853981633974483)
    var result = V(0)
    if small.reduce_or():
        var z = (small & abs(x).ge(1e-18)).select(x, V(0))
        result = _four_way[12, _sinc_series(), w](z * z)
    if not small.reduce_and():
        var z = small.select(V(1), x)
        result = small.select(result, sin(z) / z)
    return result
