"""Basis impulses, endpoint conditioning and series algebra."""

from std.collections import ImmSpan
from std.math import abs, cos, inf, nan, sin
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    ChebyshevSeries,
    chebyshev_t,
    chebyshev_u,
    chebyshev_t_prime,
    chebyshev_t_many,
    chebyshev_u_many,
    chebyshev_t_prime_many,
    SpecialFunctionError,
)


def test_empty_constant_and_quadratic() raises:
    var c = List[Float64]()
    var f = ChebyshevSeries(c, 2, 6)
    assert_equal(f.value(2), 0)
    assert_equal(f.integral(), 0)
    assert_equal(len(f.coefficients()), 0)
    assert_equal(len(f.values[4](c)), 0)
    c.append(8)
    f = ChebyshevSeries(c, 2, 6)
    assert_equal(f.integral(), 16)
    assert_equal(f.value(5.5), 4)
    assert_equal(f.derivative().value(5), 0)
    c.append(-3)
    c.append(2)
    var g = ChebyshevSeries(c, 2, 6)
    var d = g.derivative()
    c.clear()
    for i in range(33):
        var x = 2 + Float64(i) / 8
        var t = (x - 4) / 2
        assert_equal(g.value(x), 2 - 3 * t + 4 * t * t)
        assert_equal(d.value(x), 4 * t - 1.5)
    assert_true(abs(g.integral() - 40.0 / 3) < 1e-14)
    assert_equal(f.value(5), 4)


def test_impulses_endpoints_and_lanes() raises:
    for n in [0, 1, 2, 3, 7, 16, 31, 64, 127, 256, 1024]:
        var c = List[Float64](length=n + 1, fill=0)
        c[n] = 2 if not n else 1
        var f = ChebyshevSeries(c)
        var d = f.derivative()
        var y: List[Float64] = [
            3,
            1,
            -1,
            0,
            1e-240,
            1 - 1.11e-16,
            -1 + 1.11e-16,
            0.5,
        ]
        for j in range(1, 35):
            var theta = Float64(j) * 0.084
            var x = cos(theta)
            y.append(x)
            assert_true(
                abs(chebyshev_t(n, x) - cos(Float64(n) * theta)) < 2e-12
            )
            assert_true(
                abs(
                    chebyshev_u(n, x) - sin(Float64(n + 1) * theta) / sin(theta)
                )
                < 3e-11
            )
        var row = ImmSpan(y)[1:]
        comptime for w in [1, 2, 4, 8]:
            var a = f.values[w](row)
            var b = chebyshev_t_many[w](n, row)
            var p = chebyshev_t_prime_many[w](n, row)
            var u = chebyshev_u_many[w](n, row)
            var dd = d.values[w](row)
            for i in range(len(row)):
                assert_true(abs(a[i] - b[i]) < 3e-12)
                assert_equal(a[i], f.value(row[i]))
                assert_true(abs(p[i] - dd[i]) < 1e-11 * (1 + Float64(n * n)))
                assert_equal(p[i], chebyshev_t_prime(n, row[i]))
                assert_equal(u[i], chebyshev_u(n, row[i]))
            assert_equal(a[0], 1)
            assert_equal(a[1], Float64(-1 if n % 2 else 1))
            assert_equal(u[0], Float64(n + 1))
            assert_equal(p[0], Float64(n * n))
        var integral = 0.0 if n % 2 else 2 / Float64(1 - n * n)
        assert_equal(f.integral(), Float64(integral))


def test_large_and_tiny_ranges() raises:
    var tiny = Float64(5e-324)
    var big = Float64.max_finite
    var linear: List[Float64] = [0, 1]
    var f = ChebyshevSeries(linear, -big, big)
    assert_equal(f.value(-big), -1)
    assert_equal(f.value(0), 0)
    assert_equal(f.value(big), 1)
    assert_equal(f.integral(), 0)
    assert_equal(f.derivative().value(0), 1 / big)
    var small = ChebyshevSeries(linear, 0, 4 * tiny)
    assert_equal(small.value(tiny), -0.5)
    assert_equal(small.value(3 * tiny), 0.5)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = small.derivative()
    var c: List[Float64] = [0, big]
    var wide = ChebyshevSeries(c, -big, big)
    assert_equal(wide.derivative().value(0), 1)
    c[0] = big
    var large = ChebyshevSeries(c)
    assert_equal(large.value(-0.5), 0)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = large.value(1)
    c[0] = tiny
    c[1] = 0
    var t = ChebyshevSeries(c)
    assert_equal(t.integral(), tiny)
    assert_equal(t.value(0.75), 0)
    var id = ChebyshevSeries(linear)
    assert_equal(id.value(1e-240), Float64(1e-240))
    assert_equal(id.value(tiny), tiny)
    assert_equal(chebyshev_t(1, big), big)
    assert_equal(chebyshev_u(2, 2), 15)
    assert_equal(chebyshev_t(4, -2), 97)


def test_errors_and_interior_origins() raises:
    var a: List[Float64] = [0, 1]
    var f = ChebyshevSeries(a)
    var g = f.copy()
    var view = g.coefficients()
    a[1] = 4
    f = ChebyshevSeries(a)
    assert_equal(view[1], 1)
    assert_equal(g.value(1), 1)
    assert_equal(f.value(1), 4)
    var xs = List[Float64](length=35, fill=0)
    for i in range(len(xs) - 1):
        xs[i] = -2
        xs[i + 1] = nan[.float64]()
        comptime for width in [1, 2, 4, 8]:
            with assert_raises(error=SpecialFunctionError.domain(i)):
                _ = g.values[width](xs)
            with assert_raises(
                error=SpecialFunctionError.nonfinite_argument(i + 1)
            ):
                _ = chebyshev_t_many[width](2, xs)
        xs[i] = 0
        xs[i + 1] = 0
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = ChebyshevSeries(a, 1, 1)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = chebyshev_u_many[8](-1, a[:0])
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = ChebyshevSeries(a, -inf[.float64](), 1)
    a[1] = nan[.float64]()
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(1)):
        _ = ChebyshevSeries(a)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = chebyshev_t(3, 1e200)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
