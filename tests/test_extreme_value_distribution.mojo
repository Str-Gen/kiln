from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, exp, log, nextafter
from datastructures import ExtremeValueDistribution, DistributionError
from continuous_model import near, check_batches


def test_standard_extreme_value() raises:
    var d = ExtremeValueDistribution()
    check_batches(d)
    check_batches(ExtremeValueDistribution(-3, 2))
    assert_equal(d.quantile(0), -inf[.float64]())
    assert_equal(d.quantile(1), inf[.float64]())
    assert_equal(d.inverse_survival(0), inf[.float64]())
    assert_equal(d.inverse_survival(1), -inf[.float64]())
    for i in range(-48, 240):
        var x = Float64(i) / 8
        var t = exp(-x)
        near(d.cdf(x), exp(-t))
        near(d.pdf(x), t * exp(-t))
    near(d.inverse_survival(1e-300), -log(Float64(1e-300)))
    near(d.survival(700), exp(Float64(-700)))
    near(d.cdf(d.quantile(1e-300)), 1e-300)


def test_location_and_scale() raises:
    var d = ExtremeValueDistribution(0, 1e-280)
    near(d.pdf(800e-280), 3.667874584177687e-68)
    assert_equal(d.pdf(-Float64.max_finite), 0)
    assert_equal(d.cdf(Float64.max_finite), 1)
    for v in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=DistributionError.invalid_location):
            _ = ExtremeValueDistribution(v, 0)
    for v in [Float64(-1), 0, nan[.float64](), inf[.float64]()]:
        with assert_raises(error=DistributionError.invalid_scale):
            _ = ExtremeValueDistribution(1, v)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
