from std.math import exp, log, sqrt, erfc, pi, inf, nan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import LognormalDistribution, NormalDistribution
from continuous_model import near, check_positive


def test_change_of_variables() raises:
    for mu in [Float64(-10), 0, 1.25, 30]:
        for sigma in [Float64(0.25), 1, 2.75]:
            var law = LognormalDistribution(mu, sigma)
            var gaussian = NormalDistribution(mu, sigma)
            assert_equal(law.pdf(0), 0.0)
            near(law.quantile(0.5), exp(mu))
            for z in [Float64(-9), -1.25, 0.25, 2, 7.5]:
                var x = exp(mu + sigma * z)
                near(law.cdf(x), gaussian.cdf(log(x)))
                near(law.survival(x), erfc(z / sqrt(Float64(2))) * 0.5)
                near(
                    law.pdf(x),
                    exp(-z * z / 2) / (x * sigma * sqrt(Float64(2 * pi))),
                )
    check_positive(LognormalDistribution(-0.25, 1.75))


def test_log_tails_and_errors() raises:
    var law = LognormalDistribution()
    for p in [Float64(1e-300), 1e-200, 1e-12, 0.125]:
        near(law.survival(law.inverse_survival(p)), p)
        near(law.quantile(p) * law.inverse_survival(p), 1)
    assert_equal(LognormalDistribution(800).quantile(0.5), inf[.float64]())
    assert_equal(LognormalDistribution(-800).quantile(0.5), 0.0)
    for v in [Float64(0), -1, inf[.float64](), nan[.float64]()]:
        with assert_raises():
            _ = LognormalDistribution(0, v)
    with assert_raises():
        _ = LognormalDistribution(nan[.float64](), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
