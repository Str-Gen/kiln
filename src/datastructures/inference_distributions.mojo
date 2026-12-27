"""Classical inference laws with explicit lower and upper tails."""
from std.math import abs, inf, isfinite, log, log1p, sqrt
from ._gamma_density import _scaled_gamma_power
from ._probability import _inverse_parts, _Shape, _TailGroup, _log_deviation
from ._special import _wide_exp
from .continuous_distribution import (
    ContinuousDistribution,
    DistributionError,
    _check_scale,
    _observations,
)
from .distributions import _gaussian_tails, _gaussian_quantile
from .incomplete_gamma import _transition, _Gamma, _lower, _upper
from .incomplete_beta import _Beta, _power, _offset
from .positive_distributions import GammaDistribution, _hazard_tails
from .location_distributions import CauchyDistribution


def _half(df: Float64) raises DistributionError -> Float64:
    var a = df * 0.5
    if not isfinite(df) or a <= 0:
        raise DistributionError.invalid_degrees
    return a


struct ChiSquaredDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Sum of squared normals, extended to positive real degrees.

    Own a gamma law with shape df/2 and scale two. Density at zero
    is infinite below two degrees, one half at two and zero above.
    The support runs from zero to positive infinity.
    """

    var _gamma: GammaDistribution

    def __init__(out self, df: Float64) raises DistributionError:
        """Check finite df with a positive representable half."""
        self._gamma = GammaDistribution(_half(df), 2)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return self._gamma.density_lanes[w](x)

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        return self._gamma.tail_lanes[w](x)

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return self._gamma.quantile_lanes[w, upper](p)


struct _BetaOdds(ImplicitlyCopyable):
    # Fast paths receive the logarithm of x/(1-x). Always evaluate
    # at the smaller coordinate so neither tail is rounded away.
    var a: Float64
    var b: Float64
    var prepared: _Shape[1]
    var log_beta: Float64

    def __init__(out self, a: Float64, b: Float64):
        self.a = a
        self.b = b
        self.prepared = _Beta.prepare[1](a, b)
        self.log_beta = self.prepared.scale
        if min(a, b) >= 8:
            self.log_beta = -a * log1p(b / a) - b * log1p(a / b) - self.log_beta

    def _edge[w: Int](self, flip: SIMD[.bool, w]) -> SIMD[.float64, w]:
        # log(c B(c,d)) at either endpoint, c the nearer shape.
        var left = (
            self.prepared.left if self.a <= 1 else log(self.a) + self.log_beta
        )
        var right = (
            self.prepared.right if self.b <= 1 else log(self.b) + self.log_beta
        )
        return flip.select(SIMD[.float64, w](right), SIMD[.float64, w](left))

    def _coords[
        w: Int
    ](self, odds: SIMD[.float64, w]) -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        var flip = odds.gt(0)
        var r = _wide_exp[w](-abs(odds))
        return (
            flip.select(V(self.b), V(self.a)),
            flip.select(V(self.a), V(self.b)),
            r / (1 + r),
        )

    def _delta[
        w: Int
    ](
        self,
        u: SIMD[.float64, w],
        v: SIMD[.float64, w],
        t: SIMD[.float64, w],
        flip: SIMD[.bool, w],
        ratio: SIMD[.float64, w],
    ) -> SIMD[.float64, w]:
        # For F, the original displacement is a*(1-F)/(1+a*F/b).
        # After reflection the ratio term is (F-1)/F. Retain the
        # original subtraction near one before multiplying by a shape.
        var d = _offset[w](u, v, t, 1 - t)
        if min(self.a, self.b) >= 8:
            var near = ratio.ge(0.5) & ratio.le(2)
            var relative = flip.select((ratio - 1) / ratio, 1 - ratio)
            d = near.select((u * relative) * (1 - t), d)
        return d

    def power[
        w: Int
    ](self, odds: SIMD[.float64, w], ratio: SIMD[.float64, w]) -> SIMD[
        .float64, w
    ]:
        comptime V = SIMD[.float64, w]
        var (u, v, t) = self._coords[w](odds)
        var edge = t.lt(1e-294) & (v * t).lt(1e-14)
        var x = edge.select(V(0.5), t)
        var y = 1 - x
        var result = _power[w](
            u,
            v,
            x,
            y,
            self._delta[w](u, v, x, odds.gt(0), ratio),
            V(self.prepared.scale),
        )
        if edge.reduce_or():
            result = edge.select(-u * abs(odds) - self.log_beta, result)
        return result

    def tails[
        w: Int
    ](
        self, odds: SIMD[.float64, w], ratio: SIMD[.float64, w]
    ) raises DistributionError -> Tuple[SIMD[.float64, w], SIMD[.float64, w]]:
        comptime V = SIMD[.float64, w]
        var (u, v, x) = self._coords[w](odds)
        var flip = odds.gt(0)
        ref z = self.prepared
        var terms = _Shape[w](
            V(z.scale),
            flip.select(V(z.right), V(z.left)),
            flip.select(V(z.left), V(z.right)),
        )
        var group: _TailGroup[w]
        try:
            var t = x.eq(0).select(V(0.5), x)
            group = _Beta._at[w](
                u, v, x, self._delta[w](u, v, t, flip, ratio), 0, terms
            )
        except:
            raise DistributionError.convergence_failure
        var edge = x.lt(1e-294) & (v * x).lt(1e-14)
        if edge.reduce_or():
            var direct = -u * abs(odds) - self._edge[w](flip)
            group.direct = edge.select(min(V(0), direct), group.direct)
            group.lower |= edge
        group.lower ^= flip
        return group.values()

    def inverse[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var x: V
        var y: V
        try:
            x, y = _inverse_parts[_Beta, w, upper, True](
                V(self.a), V(self.b), p, 0
            )
        except:
            raise DistributionError.convergence_failure
        var odds = log(x) - log(y)
        var edge = min(x, y).lt(1e-294) & (min(x, y) * max(self.a, self.b)).lt(
            1e-14
        )
        if edge.reduce_or():
            # Near zero I_x(a,b)=x^a/(a B(a,b)) to first order.
            # The true coordinate can be smaller than a binary64 quantum.
            # Only neglect the other factor when its log correction
            # (the opposite shape times that coordinate) is tiny too.
            var flip = y.lt(x)
            var k = flip.select(V(self.b), V(self.a))
            var lp = (~flip if upper else flip).select(log1p(-p), log(p))
            var l = (lp + self._edge[w](flip)) / k
            odds = edge.select(flip.select(-l, l), odds)
        return odds


struct StudentsTDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Symmetric Student law on the whole real line with positive degrees.

    Own the beta normalization. Inverses give signed infinite endpoints.
    Queries use bounded incomplete-beta evaluation and constant space.
    """

    var _df: Float64
    var _beta: _BetaOdds
    var _log_df: Float64

    def __init__(out self, df: Float64) raises DistributionError:
        """Require finite degrees with a positive representable half."""
        self._df = df
        self._beta = _BetaOdds(_half(df), 0.5)
        self._log_df = log(df)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        if self._df == 1:
            return CauchyDistribution().density_lanes[w](x)
        if self._df >= 1e18:
            return _wide_exp[w](
                (-0.5 * x) * x - Float64(0.91893853320467274178)
            )
        var log_ratio = 2 * log(abs(x)) - self._log_df
        var l = log1p(_wide_exp[w](-abs(log_ratio))) + max(
            log_ratio, SIMD[.float64, w](0)
        )
        return _wide_exp[w](
            -self._beta.log_beta - 0.5 * self._log_df - (self._beta.a + 0.5) * l
        )

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        if self._df == 1:
            return CauchyDistribution().tail_lanes[w](x)
        if self._df >= 1e18:
            return _gaussian_tails[w](x)
        var (lower, _) = self._beta.tails[w](self._log_df - 2 * log(abs(x)), x)
        var half = 0.5 * lower
        return x.lt(0).select(half, 1 - half), x.lt(0).select(1 - half, half)

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        if self._df == 1:
            return CauchyDistribution().quantile_lanes[w, upper](p)
        if self._df >= 1e18:
            return _gaussian_quantile[w, upper](p, 0, 1)
        var negative = p.gt(0.5) if upper else p.lt(0.5)
        var t = 2 * min(p, 1 - p)
        var odds = self._beta.inverse[w, False](t)
        var h = _wide_exp[w](0.5 * (self._log_df - odds))
        return negative.select(-h, h)


struct FisherFDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Ratio of two independent chi-squared values divided by their degrees.

    Own the beta normalization. The support runs from zero to infinity.
    Queries use bounded incomplete-beta evaluation in constant space.
    """

    var _beta: _BetaOdds
    var _shift: Float64

    def __init__(out self, df1: Float64, df2: Float64) raises DistributionError:
        """Check numerator then denominator degrees, each with a positive finite half.
        """
        var a = _half(df1)
        var b = _half(df2)
        self._beta = _BetaOdds(a, b)
        self._shift = log(a) - log(b)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var lx = log(x.gt(0).select(x, V(1)))
        var density = _wide_exp[w](
            self._beta.power[w](lx + self._shift, x) - lx
        )
        var limit = Float64(0)
        if self._beta.a < 1:
            limit = inf[.float64]()
        elif self._beta.a == 1:
            limit = 1
        return x.gt(0).select(density, x.eq(0).select(V(limit), V(0)))

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        return self._beta.tails[w](
            log(max(x, SIMD[.float64, w](0))) + self._shift, x
        )

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return _wide_exp[w](self._beta.inverse[w, upper](p) - self._shift)


struct InverseGammaDistribution(ContinuousDistribution, ImplicitlyCopyable):
    """Scale divided by a unit-scale gamma variable of positive shape.

    Own the normalization and scale. The positive half-line is the
    support. Return zero density at zero. Use bounded gamma kernels
    in constant space. Logs retain small probabilities directly.
    """

    var _gamma: GammaDistribution
    var _log_factor: Float64
    var _factor: Float64
    var _scale: Float64

    def __init__(
        out self, shape: Float64, scale: Float64 = 1
    ) raises DistributionError:
        """Check positive finite shape then scale in constant work."""
        self._gamma = GammaDistribution(shape)
        _check_scale(scale)
        self._factor = scale
        self._scale = 0
        self._log_factor = log(scale)

    def mean(self) -> Float64:
        """Return scale/(shape-1) or positive infinity for shape at most one."""
        if self._gamma._a <= 1:
            return inf[.float64]()
        return self._factor / (self._gamma._a - 1)

    def variance(self) -> Float64:
        """Return the variance or positive infinity for shape at most two."""
        if self._gamma._a <= 2:
            return inf[.float64]()
        var s = self.mean() / sqrt(self._gamma._a - 2)
        return s * s

    def _argument[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        if self._factor >= 1e-294 and isfinite(self._factor):
            return self._factor / x
        return _wide_exp[w](self._log_factor - log(x))

    def _delta[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        # Preserve the displacement even if the quotient rounds to one.
        # The scaled chi-square parameterization has an exact scale.
        if self._scale:
            return (self._scale - x) / x
        comptime V = SIMD[.float64, w]
        var a = V(self._gamma._a)
        if self._factor > 1e308:
            var h = x * 0.5
            return (-h).fma(a, V(0.5 * self._factor)) / (a * h)
        return (-x).fma(a, V(self._factor)) / (a * x)

    def _density_log[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var safe = x.gt(0).select(x, V(1))
        var lx = log(safe)
        var z = self._argument[w](safe)
        var ok = isfinite(z) & z.ge(1e-294)
        var a = self._gamma._a
        var v = _scaled_gamma_power[w](
            V(a), ok.select(z, V(1)), V(self._gamma._normalizer)
        )
        if not ok.reduce_and():
            var tail = V(-inf[.float64]())
            if a < 32:
                tail = z.lt(1).select(
                    (self._log_factor - lx) * a + self._gamma._normalizer, tail
                )
            else:
                tail = z.lt(1).select(
                    self._gamma._normalizer
                    + a * (self._log_factor - lx - log(a) + 1),
                    tail,
                )
            v = ok.select(v, tail)
        if a >= 512:
            var d = self._delta[w](safe)
            var near = abs(d).le(0.25)
            if near.reduce_or():
                var h = near.select(d, V(0))
                var centered = self._gamma._normalizer - (a * h) * (
                    h * _log_deviation[w](h)
                )
                v = near.select(centered, v)
        return x.gt(0).select(v - lx, V(-inf[.float64]()))

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return _wide_exp[w](self._density_log[w](x))

    def log_pdf(self, x: Float64) raises DistributionError -> Float64:
        """Log density at finite x. Zero density off support maps to -infinity.
        """
        _observations[1](x)
        return self._density_log[1](x)

    def _log_tail[
        upper: Bool
    ](self, x: Float64) raises DistributionError -> Float64:
        _observations[1](x)
        if x <= 0:
            return 0.0 if upper else -inf[.float64]()
        var a = self._gamma._a
        var z = self._argument[1](x)
        if not isfinite(z):
            return 0.0 if upper else -inf[.float64]()
        if a >= 512:
            var d = self._delta[1](x)
            if abs(d) <= 0.25:
                return _TailGroup[1](_transition[1](a, d), d < 0, 0).log_side(
                    upper
                )
        var power = self._density_log[1](x) + log(x)
        if z < 1e-294:
            var t = power - log(a)
            if a <= 2:
                t = (self._log_factor - log(x)) * a - self._gamma._log_gamma_one
            return _TailGroup[1](t, True, power).log_side(upper)
        try:
            # Standard tails can stop once the result rounds to zero.
            # Continue the series or fraction for logarithmic queries.
            if power < -1000 and not (a <= 1 and z <= 1):
                var value: Float64
                if z <= a:
                    value = _lower[1](a, z, power, 0)
                elif z > 1e20:
                    value = power - log(z - a)
                else:
                    value = _upper[1](a, z, power, 0)
                return _TailGroup[1](value, z <= a, power).log_side(upper)
            var prepared = _Shape[1](
                self._gamma._normalizer, self._gamma._log_gamma_one, 0
            )
            return _Gamma.evaluate[1](a, 0, z, 0, prepared).log_side(upper)
        except:
            raise DistributionError.convergence_failure

    def log_cdf(self, x: Float64) raises DistributionError -> Float64:
        """Log lower probability. Retain tails below the Float64 exponent range.
        """
        return self._log_tail[False](x)

    def log_survival(self, x: Float64) raises DistributionError -> Float64:
        """Log upper probability without subtracting the rounded lower tail."""
        return self._log_tail[True](x)

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        var safe = x.gt(0).select(x, V(1))
        var z = self._argument[w](safe)
        var finite = isfinite(z)
        var (high, low) = self._gamma.tail_lanes[w](finite.select(z, V(1)))
        if self._gamma._a <= 2:
            var edge = z.lt(1e-294)
            if edge.reduce_or():
                var t = (
                    self._log_factor - log(safe)
                ) * self._gamma._a - self._gamma._log_gamma_one
                var (p, q) = _hazard_tails[w](-t)
                high = edge.select(q, high)
                low = edge.select(p, low)
        if self._gamma._a >= 512:
            var d = self._delta[w](safe)
            var near = abs(d).le(0.25)
            if near.reduce_or():
                var direct = _transition[w](
                    V(self._gamma._a), near.select(d, V(0))
                )
                var group = _TailGroup[w](direct, d.lt(0), V(0))
                var (p, q) = group.values()
                high = near.select(p, high)
                low = near.select(q, low)
        var live = finite & x.gt(0)
        return live.select(low, V(0)), live.select(high, V(1))

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        var z = self._gamma.quantile_lanes[w, not upper](p)
        var edge = z.lt(1e-294)
        if (
            self._factor >= 1e-294
            and isfinite(self._factor)
            and not edge.reduce_or()
        ):
            return self._factor / z
        var lz = log(z)
        if self._gamma._a <= 2 and edge.reduce_or():
            var lp = log(p) if upper else log1p(-p)
            lz = edge.select(
                (lp + self._gamma._log_gamma_one) / self._gamma._a, lz
            )
        var scaled = _wide_exp[w](self._log_factor - lz)
        if self._factor >= 1e-294 and isfinite(self._factor):
            # A neighbor requiring logarithmic recovery must not change
            # rounding in lanes that can divide directly.
            return edge.select(scaled, self._factor / z)
        return scaled


struct InverseChiSquaredDistribution(
    ContinuousDistribution, ImplicitlyCopyable
):
    """Reciprocal chi-squared with an optional positive scale.

    Own the gamma normalization. The support runs from zero to infinity.
    Density at zero vanishes. Use bounded gamma kernels in constant space.
    """

    var _law: InverseGammaDistribution

    def __init__(out self, df: Float64 = 1) raises DistributionError:
        """Use the unscaled reciprocal 1/chi-square(df)."""
        self._law = InverseGammaDistribution(_half(df), 0.5)

    def __init__(
        out self, df: Float64, scale: Float64
    ) raises DistributionError:
        """Use df*scale/chi-square(df). Check degrees before scale."""
        var a = _half(df)
        _check_scale(scale)
        self._law = InverseGammaDistribution(a)
        # Keep the factors separate if their product is outside range.
        self._law._factor = a * scale
        self._law._scale = scale
        self._law._log_factor = log(a) + log(scale)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return self._law.density_lanes[w](x)

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        return self._law.tail_lanes[w](x)

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return self._law.quantile_lanes[w, upper](p)
