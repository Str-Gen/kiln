"""Real Bessel waves, normalized Wronskians and integer limits."""

from std.math import abs, cos, inf, j0, j1, nan, pi, sin, sqrt, y0, y1
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    cyl_bessel_j,
    cyl_bessel_j_many,
    cyl_neumann,
    cyl_neumann_many,
    SpecialFunctionError,
)
from wave_model import near


def test_pinned_orders() raises:
    for x in [
        1.0e-20,
        0.25,
        0.75,
        1.0,
        1.99,
        2.0,
        2.01,
        3.54,
        8.0,
        17.0,
        35.0,
        1e6,
        1e18,
    ]:
        near(cyl_bessel_j(0, x), j0(x), 1)
        near(cyl_bessel_j(1, x), j1(x), 1)
        near(cyl_neumann(0, x), y0(x), 1)
        near(cyl_neumann(1, x), y1(x), 1)
        near(cyl_bessel_j(-1, x), -j1(x), 1)
        near(cyl_bessel_j(1, -x), -j1(x), 1)
        near(cyl_neumann(-1, x), -y1(x), 1)


def test_half_order_and_reflection() raises:
    for x in [
        1e-300,
        1e-30,
        0.1,
        1.5,
        2.0,
        2.001,
        3.0,
        4.0,
        5.25,
        19.5,
        24.0,
        42.0,
        150.0,
        1e30,
    ]:
        var a = sqrt(2 / Float64(pi)) / sqrt(x)
        near(cyl_bessel_j(0.5, x), a * sin(x), a * min(x, 1.0))
        near(cyl_bessel_j(-0.5, x), a * cos(x), a)
        near(cyl_neumann(0.5, x), -a * cos(x), a)
        near(cyl_neumann(-0.5, x), a * sin(x), a * min(x, 1.0))


def test_wronskian_and_recurrence() raises:
    for v in [
        0.0,
        1e-14,
        0.125,
        0.499,
        0.505,
        1.0,
        2.25,
        4.5,
        11.0,
        64.75,
        193.0,
    ]:
        for x in [
            0.125,
            1.25,
            2.0,
            2.01,
            3.5,
            6.0,
            17.5,
            23.999,
            24.0,
            41.125,
            192.25,
            257.0,
        ]:
            if v > 128 and x < 11:
                continue
            var a = cyl_bessel_j(v, x)
            var b = cyl_bessel_j(v + 1, x)
            var c = cyl_neumann(v, x)
            var d = cyl_neumann(v + 1, x)
            near((b * c - a * d) * x, 2 / Float64(pi))
            near(
                cyl_bessel_j(v + 2, x) + a, 2 * (v + 1) * b / x, abs(a) + abs(b)
            )
            near(
                cyl_neumann(v + 2, x) + c, 2 * (v + 1) * d / x, abs(c) + abs(d)
            )


def test_integer_series_and_symmetry() raises:
    for n in range(13):
        for x in [0.001, 0.2, 0.75, 1.25, 2.0, 3.25]:
            var term = Float64(1)
            for k in range(1, n + 1):
                term *= x / (2 * Float64(k))
            var sum = term
            for k in range(1, 30):
                term *= (-0.25 * x * x) / Float64(k * (k + n))
                sum += term
            near(cyl_bessel_j(Float64(n), x), sum)
            var parity = Float64(1 - 2 * (n % 2))
            near(cyl_bessel_j(Float64(n), -x), parity * sum)
            near(cyl_bessel_j(-Float64(n), -x), sum)


def test_spans_and_failures() raises:
    var data: List[Float64] = [
        -1,
        0.002,
        0.125,
        1.75,
        2.01,
        2.5,
        3.0,
        6.75,
        19,
        24,
        36,
        255,
        1e15,
        3.75,
    ]
    var xs = data[1:]
    for v in [-2.5, -1.25, 0.0, 1.0, 3.25, 5.125, 32.0]:
        comptime for w in [1, 2, 4, 8]:
            var j = cyl_bessel_j_many[w](v, xs)
            var y = cyl_neumann_many[w](v, xs)
            for i in range(len(xs)):
                near(j[i], cyl_bessel_j(v, xs[i]))
                near(y[i], cyl_neumann(v, xs[i]))
            assert_equal(len(cyl_neumann_many[w](v, xs[:0])), 0)
    assert_equal(cyl_bessel_j(0, 0), 1)
    assert_equal(cyl_bessel_j(-3, 0), 0)
    assert_equal(cyl_bessel_j(0.5, 0), 0)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = cyl_bessel_j(0.3, -1)
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = cyl_neumann_many[2](nan[.float64](), data[:0])
    data[8] = 0
    data[9] = inf[.float64]()
    with assert_raises(error=SpecialFunctionError.pole(7)):
        _ = cyl_neumann_many[4](2, data[1:])
    with assert_raises(error=SpecialFunctionError.overflow(1)):
        _ = cyl_neumann_many[4](1024, data[12:14])


def test_singular_boundary() raises:
    # Adjacent binary64 inputs on either side of the overflow
    # midpoint for -Gamma(5/4)*(2/x)^(5/4)/pi.
    var x: List[Float64] = [1.8424449330741404e-247, 1.8424449330741401e-247]
    near(cyl_neumann(1.25, x[0]), -Float64.max_finite)
    with assert_raises(error=SpecialFunctionError.overflow(1)):
        _ = cyl_neumann_many[4](1.25, x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
