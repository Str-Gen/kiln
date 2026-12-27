from std.math import sqrt, pi, atan, inf, nan, abs
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import SkewNormalDistribution, NormalDistribution
from continuous_model import near
from location_model import check_real


def test_special_shapes() raises:
    var normal = NormalDistribution()
    var same = SkewNormalDistribution()
    var d = SkewNormalDistribution(0, 1, 1)
    for i in range(-40, 41):
        var x = Float64(i) / 4
        near(same.cdf(x), normal.cdf(x))
        near(same.survival(x), normal.survival(x))
        near(same.pdf(x), normal.pdf(x))
        near(d.cdf(x), normal.cdf(x) * normal.cdf(x))
        near(d.pdf(x), 2 * normal.cdf(x) * normal.pdf(x))
    for p in [Float64(1e-300), 1e-100, 1e-5, 0.1, 0.5, 0.9]:
        near(d.quantile(p), normal.quantile(sqrt(p)))
    check_real(same)
    check_real(d)


def test_shape_and_reflection() raises:
    for a in [Float64(0.125), 0.75, 2, 9, 65]:
        var d = SkewNormalDistribution(0, 1, a)
        var r = SkewNormalDistribution(0, 1, -a)
        near(d.cdf(0), atan(1 / a) / Float64(pi))
        near(d.pdf(0), 1 / sqrt(Float64(2 * pi)))
        for x in [Float64(-2), -1, -0.01, 0, 0.125, 1, 2, 4, 8]:
            near(d.pdf(x), r.pdf(-x))
            near(d.survival(x), r.cdf(-x))
            near(d.cdf(x), r.survival(-x))
        for p in [
            Float64(1e-300),
            1e-100,
            1e-20,
            0.0001,
            0.1,
            0.45,
            0.55,
            0.95,
        ]:
            var low = d.quantile(p)
            near(d.cdf(low), p)
            near(d.survival(d.inverse_survival(p)), p)
            near(low, -r.inverse_survival(p))
        check_real(d)
        check_real(r)


def test_normalization_and_shape_errors() raises:
    var d = SkewNormalDistribution(-2, 1.5, -4)
    var whole = Float64(0)
    var left = Float64(0)
    for i in range(8192):
        var x = Float64(i) / 256 - 18
        var f = d.pdf(x) + 4 * d.pdf(x + 1.0 / 512) + d.pdf(x + 1.0 / 256)
        whole += f
        if x < -2:
            left += f
    near(whole / (6 * 256), 1)
    near(left / (6 * 256), d.cdf(-2))
    var extreme = SkewNormalDistribution(0, 1, 1e200)
    near(extreme.cdf(0), 1e-200 * Float64(1 / pi))
    assert_true(abs(extreme.quantile(0.5) - 0.6744897501960817) < 1e-12)
    assert_equal(extreme.cdf(-1), 0.0)
    for bad in [nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = SkewNormalDistribution(bad)
        with assert_raises():
            _ = SkewNormalDistribution(1, 1, bad)
    for bad in [Float64(0), -1, nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = SkewNormalDistribution(0, bad)


def test_gradual_underflow() raises:
    var g = SkewNormalDistribution(0, 1e120, 0.0625)
    near(g.cdf(-3.793774319066148e121), 5.425155e-317)
    near(g.survival(3.8241245136186775e121), 5.766e-320)
    var p = Float64(5.562684646268003e-309)
    for shape in [Float64(1e308), Float64.max_finite]:
        var d = SkewNormalDistribution(0, 1, shape)
        near(d.cdf(d.quantile(p)), p)
        near(d.survival(d.inverse_survival(p)), p)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
