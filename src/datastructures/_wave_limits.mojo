"""Resolve rare binary64 overflow decisions for singular cylinder solutions."""

from std.math import abs, copysign, ldexp, pi, round
from ._binary_scale import _Wide, _rescale
from ._float_pair import _FloatPair
from .gamma_functions import _log_gamma_part


def _gamma_log(x: _FloatPair) -> _FloatPair:
    return _log_gamma_part(x) - _log_gamma_part(_FloatPair(1))


def _bounded_exp(x: _FloatPair) -> _FloatPair:
    # Only for |x| < 100. Remove a power of two, retaining the low
    # bits of the argument through the Taylor polynomial.
    comptime F = _FloatPair
    var e = round(x.hi * Float64(1.44269504088896340736))
    var z = x - F(e) * F.ln_two()
    var total = F(1)
    for k in range(20, 0, -1):
        total = F(1) + z * total / F(Float64(k))
    return total * F(ldexp(Float64(1), Int32(e)))


def _small_slope[
    modified: Bool
](v: _FloatPair, log_x: _FloatPair, a: Float64, b: Float64) -> _FloatPair:
    # For |v|<=1/8 the two powers x^v and x^-v can both contribute
    # to the derivative even when x is subnormal. Compute x*y'
    # with a separate residual and no 1/v.
    comptime F = _FloatPair
    var z = v * (F.ln_two() - log_x)
    var l = _gamma_log(F(1) + v) + z
    var p = _bounded_exp(l)
    var q = _bounded_exp(_gamma_log(F(1) - v) - z)
    var first = F(a) * v / p
    comptime if modified:
        return first - F(b * 0.5) * (p + q)
    else:
        var circle = F(Float64(pi), 1.2246467991473532072e-16)
        var angle = circle * v
        var square = angle * angle
        var c = F(1)
        for k in range(12, 0, -1):
            c = F(1) - c * square / F(Float64(2 * k * (2 * k - 1)))
        return first + F(b) * (p + c * q) / circle


@inline(.never)
def _limit_value[
    modified: Bool
](
    value: _Wide,
    v: Float64,
    x: Float64,
    a: Float64,
    b: Float64,
    derivative: Bool,
    scaled: Bool,
    second: Bool,
) -> Float64:
    # Enter only near 2^1024 with x<=1 and ordinary-sized weights.
    # Work in logs until the difference from the binary exponent is
    # small. A rounded log alone cannot decide the overflow midpoint.
    comptime F = _FloatPair
    var order = F(v)
    var log_x = F(x).log()
    var log_y: F
    if v <= 0.125:
        if not derivative:
            return value.value()
        var y = _small_slope[modified](order, log_x, a, b)
        if y.hi == 0:
            return value.value()
        log_y = (y if y.hi > 0 else F(0) - y).log() - log_x
    else:
        if b == 0:
            return value.value()
        # At this boundary x^v is negligible next to the singular
        # branch. Its series begins with Gamma(v)*(2/x)^v, times
        # -1/pi for Y or 1/2 for K. Above x=1e-80 overflow requires
        # v>3 and the first few terms suffice well before k=v.
        log_y = (
            _gamma_log(order) + order * (F.ln_two() - log_x) + F(abs(b)).log()
        )
        var sum = order if derivative else F(1)
        if x > 1e-80:
            var arg = F(x) * F(x) * F(-0.25 if modified else 0.25)
            var term = F(1)
            for k in range(1, 21):
                var d = F(Float64(k))
                if d.hi >= v:
                    break
                term = term * arg / (d * (order - d))
                sum = sum + term * (order - F(2) * d if derivative else F(1))
                if abs(term.hi) < 1e-29:
                    break
        log_y = log_y + sum.log()
        if derivative:
            log_y = log_y - log_x
        comptime if modified:
            log_y = log_y - F.ln_two()
            if scaled:
                log_y = log_y + F(x if second else -x)
        else:
            log_y = log_y - F(Float64(pi), 1.2246467991473532072e-16).log()
    var delta = (log_y - F(1024) * F.ln_two()).hi
    if abs(delta) > 1e-8:
        return value.value()
    return copysign(
        _rescale(1 + delta.fma(delta * 0.5, delta), 1024), value.fraction
    )
