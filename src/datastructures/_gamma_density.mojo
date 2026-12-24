"""Scaled gamma density and stable normalization near shape one."""

from std.math import abs, lgamma, log, log1p
from ._special import _stirling_correction
from .gamma_functions import _log_difference


def _gamma_one[w: Int](a: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # log Gamma(1+a) for 0<a<=1. Retain the supplied displacement
    # rather than rounding 1+a for a close to zero.
    comptime V = SIMD[.float64, w]
    var small = a.lt(0.125)
    var value = V(0)
    if small.reduce_or():
        var z = small.select(a, V(0.0625))
        value = -_log_difference[w](V(1), z, V(1) + z)
    if not small.reduce_and():
        value = small.select(value, lgamma(V(1) + a))
    return value


def _gamma_power[
    w: Int
](a: SIMD[.float64, w], x: SIMD[.float64, w]) -> SIMD[.float64, w]:
    return _scaled_gamma_power[w](a, x, _gamma_normalizer[w](a))


def _gamma_normalizer[w: Int](a: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # Log density scale. Center the exponent at x=a for large a.
    comptime V = SIMD[.float64, w]
    var small = a.lt(32)
    var scale = V(0)
    if small.reduce_or():
        var z = small.select(a, V(1))
        var log_gamma = lgamma(z)
        var tiny = z.lt(1e-15)
        if tiny.reduce_or():
            log_gamma = tiny.select(-log(z), log_gamma)
        scale = -log_gamma
        if small.reduce_and():
            return scale
    var u = small.select(V(32), a)
    var center = (
        0.5 * log(u)
        - Float64(0.91893853320467274178)
        - _stirling_correction[w, 5](V(1) / u)
    )
    return small.select(scale, center)


def _scaled_gamma_power[
    w: Int
](
    a: SIMD[.float64, w],
    x: SIMD[.float64, w],
    center: SIMD[.float64, w],
) -> SIMD[.float64, w]:
    # log(x^a exp(-x) / Gamma(a)). Both arguments are positive.
    comptime V = SIMD[.float64, w]
    var small = a.lt(32)
    var power = V(0)
    if small.reduce_or():
        power = small.select(a, V(1)) * log(x) - x + center
        if small.reduce_and():
            return power
    var u = small.select(V(32), a)
    var d = (x - u) / u
    var near = abs(d).lt(0.125)
    var tail = V(0)
    if near.reduce_or():
        var h = near.select(d, V(0))
        var f = V(-Float64(1) / 20)
        comptime for j in range(19, 1, -1):
            f = f.fma(h, V(Float64(1 if j % 2 else -1) / Float64(j)))
        tail = center + (u * h) * (h * f)
    var low = d.lt(-0.5)
    if low.reduce_or():
        tail = low.select(center + u * (log(x) - log(u)) - (x - u), tail)
    var far = ~(near | low)
    if far.reduce_or():
        var t = far.select(d, V(0))
        tail = far.select(center + u * (log1p(t) - t), tail)
    return small.select(power, tail)
