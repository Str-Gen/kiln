"""A skew normal with direct tail integration and bracketed inversion."""
from std.builtin.globals import global_constant
from std.math import abs, atan2, erf, erfc, exp, inf, isfinite, log, pi, sqrt
from ._probability import _mills
from ._special import _wide_exp
from .continuous_distribution import ContinuousDistribution, DistributionError
from .distributions import _gaussian_quantile, _gaussian_tails
from .location_distributions import _Location
from .owens_t import _normal, _integral, _wedge_factor
from .quadrature import _gauss_table


comptime _INV_SQRT_2 = Float64(0.70710678118654752440)
comptime _INV_SQRT_TAU = Float64(0.39894228040143267794)
comptime _LOG_SQRT_TAU = Float64(0.91893853320467274178)


def _log_normal[
    w: Int
](h: SIMD[.float64, w], q: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # h>=0. A normal probability can underflow long before the ratio
    # needed by the inverse or the scaled density.
    comptime V = SIMD[.float64, w]
    var large = h.ge(8)
    var result = log(q)
    if large.reduce_or():
        var z = large.select(h, V(8))
        result = large.select(
            (-0.5 * z) * z - _LOG_SQRT_TAU + log(_mills[w](z)), result
        )
    return result


def _log_density[
    w: Int
](h: SIMD[.float64, w], v: SIMD[.float64, w], negative: SIMD[.bool, w]) -> SIMD[
    .float64, w
]:
    var q = _normal[w](v)
    var log_phi = log(1 - q)
    if negative.reduce_or():
        log_phi = negative.select(_log_normal[w](v, q), log_phi)
    return (-0.5 * h) * h - Float64(0.22579135264472743236) + log_phi


def _outer_wedge[
    w: Int
](h: SIMD[.float64, w], v: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # v=a*h > 1.5. After u=h*t-v the log tail is a known
    # exponent plus log(h/pi) and the log of a positive integral.
    # Choose the endpoint D so v*D+D^2/2=44. The denominator grows
    # and the exponent falls faster than at the endpoint thereafter.
    comptime V = SIMD[.float64, w]
    comptime table = _gauss_table[32]()
    ref nodes = global_constant[table]()
    var d = V(88) / (sqrt(v * v + 88) + v)
    var h2 = h * h
    var acc = V(0)
    for i in range(32):
        var u = d * (0.5 * (1 + nodes[i]))
        var z = v + u
        var f = exp(-u * (v + 0.5 * u)) / z.fma(z, h2)
        acc = f.fma(V(nodes[32 + i]), acc)
    return acc * d * Float64(0.5 / pi)


def _wedge[
    w: Int, logs: Bool
](
    h: SIMD[.float64, w], v: SIMD[.float64, w], a: Float64, q: SIMD[.float64, w]
) -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
    # P(X<=-h) for unit scale and a>0. The return pair contains
    # the probability and, when requested, its natural logarithm.
    comptime V = SIMD[.float64, w]
    var live = h.lt(40) & v.lt(40)
    var inner = live & v.le(1.5)
    var result = V(0)
    var lp = V(-inf[.float64]())
    if inner.reduce_or():
        var x = inner.select(h, V(0))
        var y = inner.select(v, V(0))
        if a <= 1:
            var (factor, b) = _wedge_factor[w, 16](x, V(a))
            var diff = q - (2 * factor * b) * _wide_exp[w]((-0.5 * x) * x)
            result = inner.select(diff, result)
            comptime if logs:
                lp = log(result)
                var far = inner & h.ge(32)
                if far.reduce_or():
                    var coeff = (
                        _INV_SQRT_TAU * _mills[w](max(h, V(8))) - 2 * factor * b
                    )
                    lp = far.select((-0.5 * h) * h + log(coeff), lp)
        else:
            # T(h,a)+T(ah,1/a) gives this expression with a small
            # slope, avoiding cancellation against the half at h=0.
            var reflected = 2 * _integral[w, 16](y, V(1 / a)) - _normal[w](
                y
            ) * erf(x * _INV_SQRT_2)
            result = inner.select(reflected, result)
            comptime if logs:
                lp = log(result)
    var outer = live & ~inner
    if outer.reduce_or():
        var x = outer.select(h, V(1))
        var y = outer.select(v, V(2))
        var factor = _outer_wedge[w](x, y)
        var exponent = -0.5 * x.fma(x, y * y)
        # Multiply the geometric factors first so a nearly subnormal
        # exponential is rounded only after scaling by the height.
        result = outer.select(_wide_exp[w](exponent) * (factor * x), result)
        comptime if logs:
            lp = outer.select(exponent + log(factor) + log(x), lp)
    return min(q, max(V(0), result)), lp


def _skew_inverse[
    w: Int, upper: Bool
](p: SIMD[.float64, w], a: Float64) raises DistributionError -> SIMD[
    .float64, w
]:
    # Reflect the entire distribution for a negative shape at the caller.
    # Solve on one of three monotone intervals. Stretch the far left by
    # max(1,a) to keep the bracket in [0,40] even for enormous shapes.
    comptime V = SIMD[.float64, w]
    var right = p.lt(0.5) if upper else p.gt(0.5)
    var t = min(p, 1 - p)
    var endpoint = t.eq(0)
    t = endpoint.select(V(0.25), t)
    var center = atan2(Float64(1), a) * Float64(1 / pi)
    var negative = ~right & t.lt(center)
    var middle = ~right & ~negative
    var scale = negative.select(V(max(a, Float64(1))), V(1))
    var stretch = min(a, 1 / a)
    var lp = log(t)
    var z = sqrt(-2 * lp)
    var ratio = max(V(0), log(center) - lp)
    z = negative.select(sqrt(2 * ratio / (1 + stretch * stretch)), z)
    z = middle.select((t - center) * 1.5, z)
    var exact = middle & t.eq(center)
    var active = ~endpoint & ~exact
    var lo = V(0)
    var hi = middle.select(V(1), V(40))
    var answer = endpoint.select(
        right.select(V(inf[.float64]()), V(-inf[.float64]())), V(0)
    )
    for iteration in range(80):
        if not active.reduce_or():
            return answer
        var h = z / scale
        var v = h * a
        if a > 1:
            v = negative.select(z, v)
        var q = _normal[w](h)
        var (small, log_small) = _wedge[w, True](h, v, a, q)
        var mass = middle.select(erf(h * _INV_SQRT_2) + small, 2 * q - small)
        var actual = negative.select(log_small, log(mass))
        var far = right & h.ge(32)
        if far.reduce_or():
            var lq = _log_normal[w](h, q)
            actual = far.select(lq + log(2 - exp(log_small - lq)), actual)
        var error = actual - lp
        var below = middle.select(error.lt(0), error.gt(0))
        lo = below.select(z, lo)
        hi = below.select(hi, z)
        var ld = _log_density[w](h, v, negative) - log(scale)
        var step = error * _wide_exp[w](actual - ld)
        var trial = z + middle.select(-step, step)
        var done = abs(error).le(5e-14) | trial.eq(z) | (hi - lo).le(z * 2e-15)
        answer = (active & done).select(negative.select(-h, h), answer)
        active &= ~done
        var inside = trial.gt(lo) & trial.lt(hi) & isfinite(trial)
        if iteration % 8 == 7:
            trial = (lo + hi) * 0.5
        else:
            trial = inside.select(trial, (lo + hi) * 0.5)
        z = active.select(trial, V(0.5))
    if active.reduce_or():
        raise DistributionError.convergence_failure
    return answer


struct SkewNormalDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Skew normal with finite signed shape on the whole real line.

    Own the checked location, positive scale and shape. Copy and
    evaluate in constant space. Tails use fixed quadrature. Each
    inverse takes at most 80 bracketed updates and reports
    convergence_failure on exhaustion. Endpoints are signed infinities.
    """

    var _place: _Location
    var _shape: Float64

    def __init__(
        out self, location: Float64 = 0, scale: Float64 = 1, shape: Float64 = 0
    ) raises DistributionError:
        """Check location and scale before the finite signed shape."""
        self._place = _Location(location, scale)
        if not isfinite(shape):
            raise DistributionError.invalid_shape
        self._shape = shape

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        var z = self._place.standard[w](x)
        if self._shape == 0:
            return _wide_exp[w](
                (-0.5 * z) * z - _LOG_SQRT_TAU - log(self._place.scale)
            )
        comptime V = SIMD[.float64, w]
        var h = abs(z)
        var v = z * self._shape
        var negative = v.lt(0)
        var u = min(v, V(0))
        var rare = (u * u + h * h).gt(1300)
        var result = V(0)
        if not rare.reduce_and():
            var norm = exp((-0.5 * z) * z) * _INV_SQRT_TAU
            result = norm * erfc(-v * _INV_SQRT_2) / self._place.scale
        if rare.reduce_or():
            var ld = _log_density[w](h, abs(v), negative)
            result = rare.select(
                _wide_exp[w](ld - log(self._place.scale)), result
            )
        return result

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        var z = self._place.standard[w](x)
        if self._shape == 0:
            return _gaussian_tails[w](z)
        if self._shape < 0:
            z = -z
        var a = abs(self._shape)
        var h = abs(z)
        var q = _normal[w](h)
        var (small, _) = _wedge[w, False](h, h * a, a, q)
        var pos = 2 * q - small
        var low = z.lt(0).select(small, 1 - pos)
        var high = z.lt(0).select(1 - small, pos)
        var central = z.ge(0) & z.lt(0.75)
        if central.reduce_or():
            low = central.select(erf(h * _INV_SQRT_2) + small, low)
        if self._shape < 0:
            return high, low
        return low, high

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        if self._shape == 0:
            return _gaussian_quantile[w, upper](
                p, self._place.at, self._place.scale
            )
        if self._shape < 0:
            return self._place.apply[w](
                -_skew_inverse[w, not upper](p, -self._shape)
            )
        return self._place.apply[w](_skew_inverse[w, upper](p, self._shape))
