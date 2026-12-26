from std.math import exp, log, inf, nan, nextafter
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import LogisticDistribution
from continuous_model import near
from location_model import symmetric


def test_log_odds_and_density() raises:
    var d = LogisticDistribution()
    symmetric(d, 0)
    symmetric(LogisticDistribution(-2, 3), -2)
    for i in range(-160, 161):
        var x = Float64(i) / 8
        var p = 1 / (1 + exp(-x))
        var q = 1 / (1 + exp(x))
        near(d.cdf(x), p)
        near(d.survival(x), q)
        near(d.pdf(x), p * q)
    for p in [Float64(0.25), nextafter(Float64(0.5), Float64(1)), 0.75]:
        near(d.quantile(p), log(p / (1 - p)))
    assert_equal(d.pdf(0), 0.25)


def test_location_and_scale() raises:
    var d = LogisticDistribution(0, 1e-300)
    near(d.pdf(800e-300), exp(Float64(-800) - log(Float64(1e-300))))
    near(
        LogisticDistribution(-1e308, 1e308).cdf(1e308),
        1 / (1 + exp(Float64(-2))),
    )
    for bad in [nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = LogisticDistribution(bad)
    for bad in [Float64(0), -1, nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = LogisticDistribution(0, bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
