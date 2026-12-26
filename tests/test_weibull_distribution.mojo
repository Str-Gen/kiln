from std.math import exp, log, sqrt, inf, nan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import ExponentialDistribution, WeibullDistribution
from continuous_model import near, check_positive


def test_cumulative_hazard() raises:
    for b in [Float64(0.125), 2, 17]:
        var law = WeibullDistribution(2, b)
        var first = WeibullDistribution(1, b)
        var expected = ExponentialDistribution(1 / b)
        for x in [Float64(1e-50), 0.5, 1, 12, 25]:
            var z = x / b
            near(law.survival(x), exp(-z * z))
            near(law.pdf(x), 2 * z * exp(-z * z) / b)
            near(first.pdf(x), expected.pdf(x))
            near(first.cdf(x), expected.cdf(x))
        for p in [Float64(1e-300), 0.125, 0.5, 0.999]:
            near(law.inverse_survival(p), b * sqrt(-log(p)))
    check_positive(WeibullDistribution(0.75, 1.25))
    check_positive(WeibullDistribution(4, 2.5))


def test_zero_and_extreme_scales() raises:
    assert_equal(WeibullDistribution(0.25).pdf(0), inf[.float64]())
    assert_equal(WeibullDistribution(1, 4).pdf(0), 0.25)
    assert_equal(WeibullDistribution(2).pdf(0), 0.0)
    var tiny = WeibullDistribution(0.5, 1e250)
    near(tiny.cdf(1e-200), 1e-225)
    near(tiny.pdf(1e-200), 0.5e-25)
    near(tiny.quantile(1e-200), 1e-150)
    near(
        WeibullDistribution(0.25, 1e-300).inverse_survival(1e-200),
        1e-300 * (-log(Float64(1e-200))) ** 4,
    )
    near(
        WeibullDistribution(0.25, 1e120).quantile(2.0663938575495626e-82),
        1.8232759726658e-207,
    )
    for v in [Float64(0), -1, inf[.float64](), nan[.float64]()]:
        with assert_raises():
            _ = WeibullDistribution(v)
        with assert_raises():
            _ = WeibullDistribution(1, v)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
