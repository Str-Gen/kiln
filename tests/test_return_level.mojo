"""Invert exceedance frequencies without rounding through CDF probabilities."""

from std.math import abs, exp, log, log1p, sqrt, inf, nan, nextafter, isinf
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import ParetoTail, StatisticsError as Failure


def near(x: Float64, y: Float64, eps: Float64 = 1e-13) raises:
    assert_true(
        x == y or abs(x - y) <= eps * abs(y),
        String("got ", x, ", expected ", y),
    )


def test_exponential_and_uniform() raises:
    var exp_fit = ParetoTail(5, 0.25, 0, 2)
    var uniform = ParetoTail[False](10, 0.5, -1, 8)
    for k in range(1, 301):
        var t = 4 * Float64(k)
        var x = 5 + 2 * log(Float64(k))
        near(exp_fit.return_level(t), x)
        near(exp_fit.tail_quantile(1 / t), x)
        near(exp_fit.tail_probability(x), 1 / t)
        var y = 2 + 16 / t
        near(uniform.return_level(t), y)
        near(uniform.tail_quantile(1 / t), y)
        near(uniform.tail_probability(y), 1 / t)
    assert_equal(exp_fit.tail_quantile(0), inf[.float64]())
    assert_equal(uniform.return_level(inf[.float64]()), 2.0)
    assert_equal(uniform.tail_probability(2), 0.0)
    assert_equal(uniform.tail_probability(-10), 0.0)
    assert_equal(uniform.tail_probability(-inf[.float64]()), 0.0)


def test_period_boundary_and_outside_domain() raises:
    var fit = ParetoTail(9, 0.3, 0.2, 2)
    var start = 1 / fit.rate()
    assert_equal(fit.tail_probability(9), 0.3)
    assert_equal(fit.tail_quantile(fit.rate()), 9.0)
    assert_equal(fit.return_level(start), 9.0)
    with assert_raises(error=Failure.invalid_probability):
        _ = fit.return_level(nextafter(start, Float64(0)))
    for x in [Float64(-1), Float64(0.4), inf[.float64](), nan[.float64]()]:
        with assert_raises(error=Failure.invalid_probability):
            _ = fit.tail_quantile(x)
    for x in [Float64(-1), Float64(0), Float64(1), nan[.float64]()]:
        with assert_raises(error=Failure.invalid_probability):
            _ = fit.return_level(x)
    with assert_raises(error=Failure.invalid_rule):
        _ = fit.tail_probability(8)
    with assert_raises(error=Failure.nonfinite_input):
        _ = fit.tail_probability(nan[.float64]())


def test_known_quantiles_and_mirrors() raises:
    for shape in [
        Float64(-0.5),
        Float64(-1e-20),
        Float64(0),
        Float64(1e-20),
        Float64(0.5),
        Float64(3),
    ]:
        var a = ParetoTail(0, 0.25, shape, 2)
        var b = ParetoTail[False](0, 0.25, shape, 2)
        var prev: Float64 = 0
        for i in range(1025):
            var t = 4 + Float64(i) / 8
            var x = a.return_level(t)
            assert_true(x >= prev)
            assert_equal(x, -b.return_level(t))
            near(a.tail_probability(x), 1 / t)
            near(b.tail_probability(-x), 1 / t)
            near(x, a.tail_quantile(1 / t))
            if shape == 0.5:
                near(x, 4 * (sqrt(t / 4) - 1))
            elif shape == -0.5:
                near(x, 4 * (1 - 1 / sqrt(t / 4)))
            elif abs(shape) < 1e-15:
                near(x, 2 * log(t / 4))
            prev = x


def test_overwide_products_and_endpoint_cancellation() raises:
    var x = ParetoTail(0, 1, 2, 1e-300)
    near(x.return_level(1e200), 5e99, 3e-13)
    near(x.tail_probability(5e99), 1e-200, 3e-13)
    var y = ParetoTail(-1e200, 1, -1, 1e200)
    near(y.tail_quantile(1e-150), -1e50, 3e-13)
    near(y.tail_probability(-1e50), 1e-150, 3e-13)
    assert_equal(y.tail_quantile(0), 0.0)
    var z = ParetoTail(-Float64.max_finite, 1, 0, Float64.max_finite)
    near(z.return_level(exp(Float64(1.5))), Float64.max_finite * 0.5)
    near(z.tail_probability(Float64.max_finite * 0.5), exp(Float64(-1.5)))
    var tiny = bitcast[.float64](UInt64(1))
    var a = ParetoTail(0, 1, tiny, 1)
    near(a.tail_quantile(tiny), -log(tiny), 2e-13)
    var b = ParetoTail(0, 1, 5, 1000)
    assert_true(isinf(b.tail_quantile(tiny)))
    var c = ParetoTail(0, 1, 0, 1)
    var p = nextafter(Float64(1), Float64(0))
    near(c.tail_quantile(p), -log1p(p - 1), 1e-15)
    assert_equal(c.tail_probability(c.tail_quantile(tiny)), tiny)


def test_batch_tails_and_rollback() raises:
    var times = List[Float64]()
    for i in range(44):
        times.append(Float64(8 + i))
    times[2] = inf[.float64]()
    times[7] = 8
    for xi in [
        Float64(-2),
        Float64(-1e-20),
        Float64(0),
        Float64(0.25),
        Float64(1e3),
    ]:
        var a = ParetoTail[False](3, 0.125, xi, 3.5)
        comptime for w in [1, 2, 4, 8]:
            for n in range(42):
                var levels = a.return_levels[w](times[1 : 1 + n])
                assert_equal(len(levels), n)
                for j in range(n):
                    near(levels[j], a.return_level(times[j + 1]))
            var invalid = times.copy()
            for j in range(1, len(invalid)):
                invalid[j] = nan[.float64]()
                with assert_raises(error=Failure.invalid_probability):
                    _ = a.return_levels[w](invalid)
                invalid[j] = times[j]


def test_bounded_levels_near_cancellation() raises:
    var periods: List[Float64] = [
        2,
        2.1,
        3,
        7,
        70,
        1e15,
        1e40,
        1e70,
        1e120,
        1e250,
        1e300,
        10,
    ]
    for shape in [-0.5, -1.0, -2.0]:
        var a = ParetoTail(-10, 0.5, shape, Float64(-10 * shape))
        comptime for w in [1, 2, 4, 8]:
            var ys = a.return_levels[w](periods)
            for i in range(len(ys)):
                var want = Float64(-10) * exp(
                    Float64(shape) * log(periods[i] / 2)
                )
                near(ys[i], want, 3e-13)
                near(a.return_level(periods[i]), want, 3e-13)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
