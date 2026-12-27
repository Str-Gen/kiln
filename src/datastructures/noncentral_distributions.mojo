"""Noncentral laws on bounded and positive support. See docs/noncentral-distributions.md."""

from std.math import inf, log, log1p
from ._poisson_mixture import _Mixture
from ._special import _wide_exp
from .bounded_distributions import BetaDistribution, _beta_edge
from .continuous_distribution import ContinuousDistribution, DistributionError
from .inference_distributions import ChiSquaredDistribution, FisherFDistribution


def _left_density(a: Float64, scale: Float64, mu: Float64) -> Float64:
    if a == 1:
        return _wide_exp[1](log(scale) - mu)
    return inf[.float64]() if a < 1 else 0


struct NoncentralBetaDistribution(ContinuousDistribution, Copyable, Movable):
    """Beta law with a noncentral numerator on [0,1].

    Own a centered Poisson table. See docs/noncentral-distributions.md
    for support limits, storage, convergence checks and query costs.
    """

    var _central: BetaDistribution
    var _mix: _Mixture[True]

    def __init__(
        out self, alpha: Float64, beta: Float64, noncentrality: Float64 = 0
    ) raises DistributionError:
        """Check positive finite shapes, then finite nonnegative noncentrality.
        """
        self._central = BetaDistribution(alpha, beta)
        self._mix = _Mixture[True](alpha, beta, noncentrality)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        ref m = self._mix
        if m.mu == 0:
            return self._central.density_lanes[w](x)
        var live = x.gt(0) & x.lt(1)
        var y = live.select(x, V(0.5))
        var a = log(y)
        var b = log1p(-y)
        var power = m.evaluate[w, False](a - b)[2]
        var left = V(_left_density(m.a, m.b, m.mu))
        var right = V(_beta_edge(m.b, m.a + m.mu))
        return live.select(
            _wide_exp[w](power - a - b),
            x.eq(0).select(left, x.eq(1).select(right, V(0))),
        )

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        if self._mix.mu == 0:
            return self._central.tail_lanes[w](x)
        var live = x.gt(0) & x.lt(1)
        var y = live.select(x, V(0.5))
        var (p, q, _) = self._mix.evaluate[w, True](log(y) - log1p(-y))
        return live.select(p, x.ge(1).select(V(1), V(0))), live.select(
            q, x.le(0).select(V(1), V(0))
        )

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        if self._mix.mu == 0:
            return self._central.quantile_lanes[w, upper](p)
        return self._mix.inverse[w, upper, True](p, 0)


struct NoncentralChiSquaredDistribution(
    ContinuousDistribution, Copyable, Movable
):
    """Squared Gaussian length with noncentrality equal to squared shift.

    Extend to positive real degrees. Own the Poisson coefficients.
    See docs/noncentral-distributions.md for costs and limitations.
    """

    var _central: ChiSquaredDistribution
    var _mix: _Mixture[False]

    def __init__(
        out self, df: Float64, noncentrality: Float64 = 0
    ) raises DistributionError:
        """Require finite positive df/2 and finite nonnegative noncentrality."""
        self._central = ChiSquaredDistribution(df)
        self._mix = _Mixture[False](df * 0.5, 1, noncentrality)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        ref m = self._mix
        if m.mu == 0:
            return self._central.density_lanes[w](x)
        var lx = log(x.gt(0).select(x, V(1)))
        var power = m.evaluate[w, False](lx - log(Float64(2)))[2]
        var left = V(_left_density(m.a, 0.5, m.mu))
        return x.gt(0).select(
            _wide_exp[w](power - lx), x.eq(0).select(left, V(0))
        )

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        if self._mix.mu == 0:
            return self._central.tail_lanes[w](x)
        var y = x.gt(0).select(x, V(1))
        var (p, q, _) = self._mix.evaluate[w, True](log(y) - log(Float64(2)))
        return x.gt(0).select(p, V(0)), x.gt(0).select(q, V(1))

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        if self._mix.mu == 0:
            return self._central.quantile_lanes[w, upper](p)
        return self._mix.inverse[w, upper, False](p, -log(Float64(2)))


struct NoncentralFDistribution(ContinuousDistribution, Copyable, Movable):
    """Ratio of independent scaled chi-squares with shifted numerator.

    Own the two shapes and mixture. Support is [0,+infinity).
    See docs/noncentral-distributions.md for costs and convergence.
    """

    var _central: FisherFDistribution
    var _mix: _Mixture[True]
    var _shift: Float64

    def __init__(
        out self, df1: Float64, df2: Float64, noncentrality: Float64 = 0
    ) raises DistributionError:
        """Check the two degrees in order, then nonnegative finite noncentrality.
        """
        self._central = FisherFDistribution(df1, df2)
        self._mix = _Mixture[True](df1 * 0.5, df2 * 0.5, noncentrality)
        self._shift = log(df1) - log(df2)

    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        ref m = self._mix
        if m.mu == 0:
            return self._central.density_lanes[w](x)
        var lx = log(x.gt(0).select(x, V(1)))
        var power = m.evaluate[w, False](lx + self._shift)[2]
        var left = V(_left_density(m.a, 1, m.mu))
        return x.gt(0).select(
            _wide_exp[w](power - lx), x.eq(0).select(left, V(0))
        )

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        if self._mix.mu == 0:
            return self._central.tail_lanes[w](x)
        var y = x.gt(0).select(x, V(1))
        var (p, q, _) = self._mix.evaluate[w, True](log(y) + self._shift)
        return x.gt(0).select(p, V(0)), x.gt(0).select(q, V(1))

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        if self._mix.mu == 0:
            return self._central.quantile_lanes[w, upper](p)
        return self._mix.inverse[w, upper, False](p, self._shift)
