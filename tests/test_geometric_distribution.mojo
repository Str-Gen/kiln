from std.testing import TestSuite, assert_raises, assert_equal
from std.math import inf, nan, nextafter, ldexp
from datastructures import GeometricDistribution, DistributionError
from continuous_model import near
from count_model import check_counts, jumps


def test_first_success() raises:
    check_counts(GeometricDistribution(1))
    check_counts(GeometricDistribution(0.5))
    check_counts(GeometricDistribution(0.017))
    var d = GeometricDistribution(0.5)
    for k in range(120):
        var m = ldexp(Float64(1), -Int32(k + 1))
        near(d.pmf(k), m)
        near(d.survival(k), m)
        assert_equal(d.inverse_survival(d.survival(k)), k)
    assert_equal(d.quantile(0.75), 1)
    assert_equal(d.inverse_survival(0.25), 1)
    jumps(d, 1e-300)


def test_rare_and_invalid() raises:
    var tiny = nextafter(Float64(0), Float64(1))
    var rare = GeometricDistribution(tiny)
    assert_equal(rare.pmf(0), tiny)
    assert_equal(rare.cdf(1), 2 * tiny)
    assert_equal(rare.quantile(tiny), 0)
    assert_equal(rare.quantile(2 * tiny), 1)
    with assert_raises[DistributionError]():
        _ = rare.quantile(0.25)
    for bad in [Float64(-1), 0, 1.1, nan[.float64](), inf[.float64]()]:
        with assert_raises[DistributionError]():
            _ = GeometricDistribution(bad)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
