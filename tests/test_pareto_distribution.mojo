from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, nextafter
from datastructures import ParetoDistribution, DistributionError
from continuous_model import near, check_batches


def test_support_and_power() raises:
    var d = ParetoDistribution(2, 3)
    check_batches(d)
    assert_equal(d.quantile(0), 2)
    assert_equal(d.quantile(1), inf[.float64]())
    assert_equal(d.inverse_survival(1), 2)
    assert_equal(d.inverse_survival(0), inf[.float64]())
    assert_equal(d.pdf(1.999), 0)
    assert_equal(d.cdf(2), 0)
    assert_equal(d.pdf(2), 1.5)
    for x in [Float64(2), 2.25, 4, 8, 1e30]:
        var y = 2 / x
        near(d.survival(x), y * y * y)
        near(d.pdf(x), 3 * y * y * y / x)
    near(d.cdf(nextafter(Float64(2), Float64(3))), 6.661338147750936e-16)


def test_scales_and_errors() raises:
    var d = ParetoDistribution(1e-280, 0.5)
    near(d.inverse_survival(1e-250), 1e220)
    near(d.survival(1e300), 1e-290)
    var steep = ParetoDistribution(1, 1e300)
    assert_equal(steep.survival(1), 1)
    assert_equal(steep.survival(2), 0)
    for v in [Float64(-1), 0, nan[.float64](), inf[.float64]()]:
        with assert_raises(error=DistributionError.invalid_scale):
            _ = ParetoDistribution(v, v)
        with assert_raises(error=DistributionError.invalid_shape):
            _ = ParetoDistribution(2, v)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
