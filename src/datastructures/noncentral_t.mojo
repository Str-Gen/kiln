"""Noncentral Student ratios by integration over a positive chi radius."""
from std.builtin.globals import global_constant
from std.math import abs, erfc, exp, expm1, inf, isfinite, log, log1p, sqrt
from ._gamma_density import _gamma_power
from ._probability import _mills
from ._special import _wide_exp
from .continuous_distribution import ContinuousDistribution, DistributionError
from .distributions import _gaussian_quantile, _gaussian_tails
from .inference_distributions import StudentsTDistribution
from .incomplete_gamma import _Gamma
from .quadrature import _gauss_table


@fieldwise_init
struct _Radius(ImplicitlyCopyable):
    var u: Float64
    var weight: Float64
    var log_weight: Float64


comptime _SQRT_HALF = Float64(0.70710678118654752440)
comptime _HALF_LOG_TAU = Float64(0.91893853320467274178)


def _panel[
    order: Int
](
    mut nodes: List[_Radius],
    n: Float64,
    left: Float64,
    right: Float64,
    *,
    origin: Bool = False,
):
    comptime table = _gauss_table[order]()
    ref g = global_constant[table]()
    var width = 0.5 * (right - left)
    var base = log(Float64(2)) + _gamma_power[1](n * 0.5, 0.5) + 0.5
    for j in range(order):
        var v = left + width * (1 + g[j])
        var u = v
        var log_weight = log(g[j + order] * width)
        if origin:
            # u=v^(8/n) absorbs the integrable singularity at zero.
            var l = log(v)
            u = exp((8 / n) * l)
            log_weight += base + log(Float64(8) / n) + 7 * l - u * u * 0.5
        else:
            log_weight += log(2 / u) + _gamma_power[1](n * 0.5, (u * 0.5) * u)
        nodes.append(_Radius(u, _wide_exp[1](log_weight), log_weight))


def _radii(
    n: Float64, offset: Float64
) raises DistributionError -> List[_Radius]:
    var outbox = List[_Radius]()
    var width = 11 + offset
    var right = sqrt(n) + width
    var left = max(Float64(0), sqrt(n) - width)
    if right - left > 512 or right <= left or left + 1 <= left:
        raise DistributionError.convergence_failure
    if left < 1:
        if n < 8:
            var end = Float64(0)
            var step = min(Float64(1), n * 0.5)
            while end < 1:
                if len(outbox) > 2048:
                    raise DistributionError.convergence_failure
                var next = Float64(1) if 1 - end <= step else (end + 1) * 0.5
                _panel[32](outbox, n, end, next, origin=True)
                end = next
        else:
            _panel[32](outbox, n, 0, 1)
        left = 1
    while left < right:
        var dense = offset > 9
        var next = min(right, left + (2.5 if dense else 5.0))
        if dense:
            _panel[32](outbox, n, left, next)
        else:
            _panel[24](outbox, n, left, next)
        left = next
    var sum = Float64(0)
    for node in outbox:
        sum += node.weight
    if not isfinite(sum) or abs(sum - 1) > 2e-12:
        raise DistributionError.convergence_failure
    return outbox^


def _lower_tail(
    n: Float64, d: Float64, k: Float64
) raises DistributionError -> Float64:
    # If k is large, the normal CDF approaches a step on our radial
    # grid. Condition on the numerator instead. Given Z+d=z>0,
    # T<=x iff the gamma variable is at least (z/k)^2/2.
    comptime table = _gauss_table[24]()
    ref g = global_constant[table]()
    var a = n * 0.5
    var prepared = _Gamma.prepare[1](a, 0)
    var left = max(Float64(0), d - 40)
    var total = Float64(0)
    var end = d + 40
    while left < end:
        var origin = left == 0
        var right = Float64(1) if origin else min(end, left + 3)
        var width = (right - left) * 0.5
        for j in range(24):
            var z = left + width * (1 + g[j])
            var w = width * g[j + 24]
            if origin:
                # The gamma tail need not be smooth at z=0.
                var sq = z * z
                var fourth = sq * sq
                w *= 8 * fourth * sq * z
                z = fourth * fourth
            var y = z / k
            var t: Float64
            try:
                t = _Gamma.evaluate[1](a, 0, y * y * 0.5, 0, prepared).log_side(
                    False
                )
            except:
                raise DistributionError.convergence_failure
            total += w * _wide_exp[1](
                512 + t - 0.5 * (z - d) * (z - d) - _HALF_LOG_TAU
            )
        left = right
    return _gaussian_tails[1](-d)[0] + total * exp(Float64(-512))


struct NoncentralTDistribution(ContinuousDistribution, Copyable, Movable):
    """Student ratio with signed normal shift, supported on the real line.

    Own the central law and a table of radial quadrature points.
    See docs/noncentral-distributions.md for work and accuracy bounds.
    """

    var _central: StudentsTDistribution
    var _df: Float64
    var _root: Float64
    var _delta: Float64
    var _nodes: List[_Radius]
    var _simple: Bool
    var _normal: Bool

    def __init__(
        out self, df: Float64, noncentrality: Float64 = 0
    ) raises DistributionError:
        """Check positive degrees, then finite signed shift."""
        self._central = StudentsTDistribution(df)
        if not isfinite(noncentrality):
            raise DistributionError.invalid_noncentrality
        self._df = df
        self._root = sqrt(df)
        self._delta = noncentrality
        self._simple = (
            self._root + abs(noncentrality) + 11 <= 26
            and abs(noncentrality) <= 9
        )
        # For bounded shift, the random scale contributes less than
        # the working tolerance at these degrees. Its quadrature grid
        # would lose the displacements around sqrt(df).
        self._normal = df >= 1e18 and abs(noncentrality) <= 128
        if noncentrality == 0 or self._normal:
            self._nodes = List[_Radius]()
        else:
            self._nodes = _radii(df, abs(noncentrality))

    def _eval[
        w: Int, tails: Bool, slope: Bool
    ](
        self,
        r: SIMD[.float64, w],
        log_c: SIMD[.float64, w],
        flip: SIMD[.bool, w],
    ) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w], SIMD[.float64, w]
    ]:
        # Reflect x onto the positive side, reflecting the shift too.
        # r=|x|/hypot(x,sqrt(df)), c=sqrt(1-r^2). Set the chi radius
        # equal to c*u so its mass stays resolvable even in far tails.
        comptime V = SIMD[.float64, w]
        var d = flip.select(V(-self._delta), V(self._delta))
        var log_scale = log_c * self._df
        var q = V(0)
        var f = V(0)
        if self._simple:
            for node in self._nodes:
                var z = r * node.u
                comptime if tails:
                    var prob = erfc((z - d) * _SQRT_HALF) * 0.5
                    q += exp((0.5 * z) * z) * node.weight * prob
                comptime if slope:
                    f += exp(z * d) * (node.u * node.weight)
            comptime if tails:
                q = _wide_exp[w](log_scale + log(q))
            comptime if slope:
                f = log(f) + log_scale - 0.5 * d * d - _HALF_LOG_TAU
        else:
            for node in self._nodes:
                var z = r * node.u
                var base = log_scale + node.log_weight + 512
                var e = base + (z - 0.5 * d) * d - _HALF_LOG_TAU
                comptime if slope:
                    f += _wide_exp[w](e) * node.u
                comptime if tails:
                    var h = z - d
                    var far = h.gt(8)
                    var prob = erfc(h * _SQRT_HALF) * 0.5
                    var v = _wide_exp[w](base + (0.5 * z) * z) * prob
                    if far.reduce_or():
                        v = far.select(
                            _wide_exp[w](e) * _mills[w](max(h, V(8))), v
                        )
                    q += v
            comptime if slope:
                f = log(f) - 512
            comptime if tails:
                q *= exp(Float64(-512))
        var p = V(0)
        comptime if tails:
            p = 1 - q
            var tiny = q.gt(0.98)
            if tiny.reduce_or():
                # On this side the unscaled conditional normal CDF is
                # positive and concentrated within the ordinary chi mass.
                var ratio = r / _wide_exp[w](log_c)
                var low = V(0)
                if (tiny & ratio.le(1)).reduce_or():
                    for node in self._nodes:
                        var h = d - ratio * node.u
                        var v = erfc(h * _SQRT_HALF) * (0.5 * node.weight)
                        if abs(self._delta) > 26:
                            var e = V(node.log_weight + 512)
                            v = erfc(h * _SQRT_HALF) * (0.5 * _wide_exp[w](e))
                            var far = h.gt(8)
                            if far.reduce_or():
                                v = far.select(
                                    _wide_exp[w](
                                        e - (h * 0.5) * h - _HALF_LOG_TAU
                                    )
                                    * _mills[w](max(h, V(8))),
                                    v,
                                )
                        low += v
                    if abs(self._delta) > 26:
                        low *= exp(Float64(-512))
                for lane in range(w):
                    if tiny[lane] and ratio[lane] > 1:
                        low[lane] = _lower_tail(self._df, d[lane], ratio[lane])
                p = tiny.select(low, p)
                q = tiny.select(1 - low, q)
            if not (p.ge(0) & q.ge(0)).reduce_and():
                raise DistributionError.convergence_failure
        return flip.select(q, p), flip.select(p, q), f

    def _coordinates[
        w: Int
    ](self, x: SIMD[.float64, w]) -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        var a = abs(x)
        var far = a.gt(self._root)
        var t = far.select(self._root / a, a / self._root)
        var h = t * t
        var log_c = -0.5 * log1p(h)
        if far.reduce_or():
            log_c += far.select(log(self._root) - log(a), V(0))
        return far.select(V(1), t) / sqrt(1 + h), log_c

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        if self._delta == 0:
            return self._central.density_lanes[w](x)
        if self._normal:
            var h = x - self._delta
            return _wide_exp[w]((-0.5 * h) * h - _HALF_LOG_TAU)
        var (r, c) = self._coordinates[w](x)
        var slope = self._eval[w, False, True](r, c, x.lt(0))[2]
        return _wide_exp[w](slope + c - log(self._root))

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        if self._delta == 0:
            return self._central.tail_lanes[w](x)
        if self._normal:
            return _gaussian_tails[w](x - self._delta)
        var (r, c) = self._coordinates[w](x)
        var (p, q, _) = self._eval[w, True, False](r, c, x.lt(0))
        return p, q

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        if self._delta == 0:
            return self._central.quantile_lanes[w, upper](p)
        if self._normal:
            return _gaussian_quantile[w, upper](p, self._delta, 1)
        # Work in u=asinh(x/sqrt(df)). The derivative in u is
        # hypot(x,sqrt(df)) times the density.
        comptime V = SIMD[.float64, w]
        var active = p.gt(0) & p.lt(1)
        var target = active.select(min(p, 1 - p), V(0.5))
        var lt = log(target)
        var high = p.le(0.5) if upper else p.gt(0.5)
        var cap = 711 + max(Float64(0), -log(self._root))
        var lo = V(-cap)
        var hi = V(cap)
        var z = _gaussian_quantile[w, False](target, 0, 1)
        var seed = (self._delta + high.select(-z, z)) / self._root
        var v = log1p(abs(seed))
        var u = seed.lt(0).select(-v, v)
        var result = V(0)
        for _ in range(128):
            if not active.reduce_or():
                break
            var h = abs(u)
            var m = -expm1(-2 * h)
            var r = m / (2 - m)
            var c = log(Float64(2)) - h - log(2 - m)
            var close = h.lt(0.75)
            if close.reduce_or():
                c = close.select(0.5 * log1p(-r * r), c)
            var (left, right, slope) = self._eval[w, True, True](r, c, u.lt(0))
            var y = high.select(right, left)
            var up = high.select(y.gt(target), y.lt(target))
            lo = (up & active).select(u, lo)
            hi = (~up & active).select(u, hi)
            var ly = log(y)
            var step = (ly - lt) * _wide_exp[w](ly - slope)
            var next = u + high.select(step, -step)
            var tol = Float64(4e-15) * (1 + h)
            var done = (
                (hi - lo).le(tol) | y.eq(target) | (y.gt(0) & abs(step).le(tol))
            )
            result = (active & done).select(u, result)
            active &= ~done
            u = active.select(
                (next.gt(lo) & next.lt(hi)).select(next, 0.5 * (lo + hi)), V(0)
            )
        if active.reduce_or():
            raise DistributionError.convergence_failure
        var mag = abs(result)
        var y = _wide_exp[w](mag + log(self._root) - log(Float64(2))) * (
            -expm1(-2 * mag)
        )
        var x = result.lt(0).select(-y, y)
        var end = V(inf[.float64]())
        return (p.eq(0) | p.eq(1)).select(high.select(end, -end), x)
