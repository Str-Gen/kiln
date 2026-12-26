from std.math import exp, inf, log, log1p, expm1, nan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    ContinuousDistribution,
    DistributionError,
    ExponentialDistribution,
)
from continuous_model import near, check_positive, check_batches


def test_rates_and_memoryless_property() raises:
    for rate in [Float64(0.125), 1, 3.25, 32]:
        var law = ExponentialDistribution(rate)
        assert_equal(law.pdf(0), rate)
        for t in [Float64(1e-300), 0.25, 2, 19]:
            near(law.pdf(t), rate * exp(-rate * t))
            near(law.survival(t), exp(-rate * t))
            near(law.cdf(t), -expm1(-rate * t))
            near(law.survival(t + 0.125), law.survival(t) * law.survival(0.125))
        for p in [Float64(1e-300), 0.25, 0.75, 0.99]:
            near(law.quantile(p), -log1p(-p) / rate)
            near(law.inverse_survival(p), -log(p) / rate)
    check_positive(ExponentialDistribution(3.75))


def test_extreme_rate_and_errors() raises:
    var law = ExponentialDistribution(1e300)
    # The upper probability rounds to zero before the density does.
    near(law.pdf(8e-298), 1e300 * exp(Float64(-400)) * exp(Float64(-400)))
    assert_equal(law.survival(8e-298), 0.0)
    near(ExponentialDistribution().survival(740), Float64(4.2e-322))
    for v in [Float64(0), -1, inf[.float64](), nan[.float64]()]:
        with assert_raises():
            _ = ExponentialDistribution(v)


# A law outside the library can share validation and batch handling.
@fieldwise_init
struct Ramp(ContinuousDistribution):
    def density_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        return (x.ge(0) & x.le(1)).select(2 * x, 0)

    def tail_lanes[
        w: Int
    ](self, x: SIMD[.float64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        comptime V = SIMD[.float64, w]
        var z = max(V(0), min(x, V(1)))
        return z * z, (1 - z) * (1 + z)

    def quantile_lanes[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.float64, w]:
        from std.math import sqrt

        return sqrt(1 - p if upper else p)


def test_custom_distribution() raises:
    check_batches(Ramp())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
