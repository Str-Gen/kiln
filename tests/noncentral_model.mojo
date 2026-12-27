"""Direct central special cases and a deliberately simple Poisson sum."""
from std.testing import assert_equal
from std.math import exp
from datastructures import (
    ContinuousDistribution,
    ChiSquaredDistribution,
    BetaDistribution,
)
from continuous_model import near


def central(
    noncentral: Some[ContinuousDistribution], base: Some[ContinuousDistribution]
) raises:
    for x in [Float64(-1), 0, 1e-90, 0.1, 0.5, 1.0, 1.5, 25, 1e70]:
        assert_equal(noncentral.pdf(x), base.pdf(x))
        assert_equal(noncentral.cdf(x), base.cdf(x))
        assert_equal(noncentral.survival(x), base.survival(x))
    for p in [Float64(0), 1e-200, 1e-10, 0.125, 0.5, 0.99, 1]:
        assert_equal(noncentral.quantile(p), base.quantile(p))
        assert_equal(noncentral.inverse_survival(p), base.inverse_survival(p))


def mixture[
    beta: Bool
](
    law: Some[ContinuousDistribution], a: Float64, b: Float64, ncp: Float64
) raises:
    for i in range(1, 38):
        var x = Float64(i) / 38 if beta else Float64(i) * 2
        var w = exp(-0.5 * ncp)
        var pdf = Float64(0)
        var low = Float64(0)
        var high = Float64(0)
        for k in range(96):
            comptime T = BetaDistribution if beta else ChiSquaredDistribution
            var d: T
            comptime if beta:
                d = BetaDistribution(a + Float64(k), b)
            else:
                d = ChiSquaredDistribution(a + 2 * Float64(k))
            var (p, q) = d.tails(x)
            pdf += w * d.pdf(x)
            low += w * p
            high += w * q
            w *= ncp / (2 * Float64(k + 1))
        near(law.pdf(x), pdf)
        near(law.cdf(x), low)
        near(law.survival(x), high)


def round_trip(law: Some[ContinuousDistribution]) raises:
    for p in [Float64(1e-8), 0.01, 0.25, 0.5, 0.75, 0.99]:
        near(law.cdf(law.quantile(p)), p, rel=2e-10)
        near(law.survival(law.inverse_survival(p)), p, rel=2e-10)
