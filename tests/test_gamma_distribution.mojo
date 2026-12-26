from std.math import exp, erf, erfc, sqrt, pi, inf, nan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import GammaDistribution
from continuous_model import near, check_positive


def test_integer_shapes_and_half_shape() raises:
    for scale in [Float64(0.125), 1, 4, 64]:
        for x in [Float64(1e-6), 0.25, 3, 7, 21, 128]:
            var y = x / scale
            var half = GammaDistribution(0.5, scale)
            near(half.cdf(x), erf(sqrt(y)))
            near(half.pdf(x), exp(-y) / sqrt(pi * x * scale))
            if y < 700:
                near(half.survival(x), erfc(sqrt(y)))
            var last = exp(-y)
            var q = last
            for n in range(1, 9):
                var law = GammaDistribution(Float64(n), scale)
                near(law.survival(x), q)
                near(law.pdf(x), last / scale)
                last *= y / Float64(n)
                q += last
    check_positive(GammaDistribution(2.5, 1.75))
    check_positive(GammaDistribution(0.375, 3.0))


def test_origin_and_scale() raises:
    assert_equal(GammaDistribution(0.5).pdf(0), inf[.float64]())
    assert_equal(GammaDistribution(1, 2).pdf(0), 0.5)
    assert_equal(GammaDistribution(2).pdf(0), 0.0)
    var law = GammaDistribution(0.5, 1e250)
    near(law.cdf(1e-200), 2 / sqrt(Float64(pi)) * 1e-225)
    near(law.pdf(1e-200), 1 / sqrt(Float64(pi)) * 1e-25)
    near(law.quantile(1e-200), Float64(pi / 4) * 1e-150)
    for p in [Float64(1e-100), 0.25, 0.9]:
        near(
            GammaDistribution(8, 3).inverse_survival(p),
            3 * GammaDistribution(8).inverse_survival(p),
        )
    for v in [Float64(0), -1, inf[.float64](), nan[.float64]()]:
        with assert_raises():
            _ = GammaDistribution(v)
        with assert_raises():
            _ = GammaDistribution(1, v)


def test_rescale_before_rounding() raises:
    from std.memory import bitcast

    # Inverting this probability at unit scale gives a subnormal.
    var p = bitcast[.float64](UInt64(4096))
    near(GammaDistribution(1.001, 1e300).quantile(p), 4.2237932821403865e-20)
    near(
        GammaDistribution(0.25, 1e120).quantile(8.199319562035192e-78),
        3.0506724986668e-189,
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
