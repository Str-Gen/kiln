from std.testing import TestSuite, assert_equal, assert_raises
from std.math import nan, inf, sqrt
from datastructures import FisherFDistribution, StudentsTDistribution
from continuous_model import near, check_positive


def test_ratio_and_reciprocal() raises:
    var a = FisherFDistribution(2, 2)
    var b = FisherFDistribution(3, 4.5)
    var c = FisherFDistribution(4.5, 3)
    check_positive(a)
    check_positive(b)
    for x in [Float64(1e-250), 1e-10, 0.01, 0.25, 1, 3, 200, 1e130]:
        near(a.cdf(x), x / (1 + x))
        near(a.pdf(x), 1 / ((1 + x) * (1 + x)))
        near(a.survival(x), 1 / (1 + x))
        near(b.cdf(x), c.survival(1 / x))
    for p in [Float64(1e-220), 1e-16, 0.01, 0.25, 0.5, 0.99]:
        near(a.quantile(p), p / (1 - p))
        near(b.quantile(p), 1 / c.inverse_survival(p))


def test_t_square_and_degrees() raises:
    for bad in [Float64(-1), 0, nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = FisherFDistribution(bad, 1)
        with assert_raises():
            _ = FisherFDistribution(1, bad)
    var law = FisherFDistribution(1, 5)
    var t = StudentsTDistribution(5)
    for x in [Float64(0.001), 0.25, 1, 100, 1e50]:
        near(law.survival(x), 2 * t.survival(sqrt(x)))
        near(law.pdf(x), t.pdf(sqrt(x)) / sqrt(x))
    assert_equal(law.pdf(0), inf[.float64]())
    assert_equal(FisherFDistribution(2, 5).pdf(0), 1.0)
    assert_equal(FisherFDistribution(3, 1).pdf(0), 0.0)
    near(FisherFDistribution(1e8, 1e8).cdf(1), 0.5)


def test_narrow_distribution_and_unequal_degrees() raises:
    # Far tails can be sensitive to the displacement from one even
    # when the transformed beta coordinate rounds near its mean.
    var f = FisherFDistribution(1e12, 1461538461538.4614)
    var x = Float64(0.99996888778562276)
    near(f.pdf(x), 8.60287019099983e-58)
    near(f.cdf(x), 9.28157117057755e-65)
    for m in [Float64(1e300), Float64.max_finite]:
        var a = FisherFDistribution(1, m)
        var b = FisherFDistribution(m, 1)
        near(a.cdf(1), 0.6826894921370859)
        near(b.cdf(1), 0.31731050786291415)
        near(a.quantile(0.5), 0.4549364231195728)
        near(b.quantile(0.5), 2.1981093383177326)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
