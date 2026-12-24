"""Modified Bessel families and exponential scaling."""

from std.math import abs, cosh, exp, nan, pi, sinh, sqrt
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    cyl_bessel_i,
    cyl_bessel_i_many,
    cyl_bessel_k,
    cyl_bessel_k_many,
    SpecialFunctionError,
)
from wave_model import near


def test_half_orders() raises:
    for x in [
        1.0e-300,
        1e-12,
        0.01,
        0.75,
        2.0,
        2.1,
        4.0,
        15.0,
        22.0,
        25.0,
        39.0,
        123.0,
        699.0,
    ]:
        var a = sqrt(2 / Float64(pi)) / sqrt(x)
        var b = sqrt(Float64(pi) / 2) / sqrt(x)
        near(cyl_bessel_i(0.5, x), a * sinh(x))
        near(cyl_bessel_i(-0.5, x), a * cosh(x))
        near(cyl_bessel_k(0.5, x), b * exp(-x))
        near(cyl_bessel_k(-0.5, x), b * exp(-x))
        near(cyl_bessel_k[scaled=True](0.5, x), b)
        near(cyl_bessel_i[scaled=True](0.5, x), a * (sinh(x) * exp(-x)))


def test_positive_series() raises:
    for n in range(9):
        for x in [0.001, 0.25, 1.25, 2.0, 3.0, 7.75, 11.0, 27.0, 32.0]:
            var term = Float64(1)
            for k in range(1, n + 1):
                term *= x / (2 * Float64(k))
            var sum = term
            for k in range(1, 87):
                term *= (0.25 * x * x) / Float64(k * (k + n))
                sum += term
            near(cyl_bessel_i(Float64(n), x), sum)
            near(cyl_bessel_i(-Float64(n), -x), Float64(1 - 2 * (n % 2)) * sum)
            near(cyl_bessel_i[True](Float64(n), x), sum * exp(-x))


def test_scaled_equations() raises:
    for v in [
        0.0,
        1e-14,
        0.125,
        0.499,
        0.55,
        1.0,
        2.25,
        4.5,
        11.0,
        64.75,
        192.0,
    ]:
        for x in [
            0.125,
            1.25,
            2.0,
            2.01,
            3.5,
            6.0,
            17.5,
            24.0,
            41.125,
            192.25,
            257.0,
            1024.0,
            1e6,
        ]:
            if v > 128 and x < 11:
                continue
            var a = cyl_bessel_i[True](v, x)
            var b = cyl_bessel_i[True](v + 1, x)
            var c = cyl_bessel_k[True](v, x)
            var d = cyl_bessel_k[True](v + 1, x)
            near((b * c + a * d) * x, 1)
            near(cyl_bessel_i[True](v + 2, x) + 2 * (v + 1) * b / x, a)
            near(cyl_bessel_k[True](v + 2, x), c + 2 * (v + 1) * d / x)
    near(cyl_bessel_k[True](0, 1e300), sqrt(Float64(pi) / 2) * 1e-150)
    near(cyl_bessel_i[True](5, 1e300), 1e-150 / sqrt(2 * Float64(pi)))


def test_spans_and_domain() raises:
    var data: List[Float64] = [
        -10,
        0.01,
        0.125,
        1.875,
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
            var a = cyl_bessel_i_many[w, True](v, xs)
            var b = cyl_bessel_k_many[w, True](v, xs)
            for i in range(len(xs)):
                near(a[i], cyl_bessel_i[True](v, xs[i]))
                near(b[i], cyl_bessel_k[True](v, xs[i]))
            assert_equal(len(cyl_bessel_k_many[w](v, xs[:0])), 0)
    assert_equal(cyl_bessel_i(0, 0), 1)
    assert_equal(cyl_bessel_i(-3, 0), 0)
    assert_equal(cyl_bessel_i(0.5, 0), 0)
    assert_equal(cyl_bessel_k(0, 1000), 0)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = cyl_bessel_k(0.5, -1)
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = cyl_bessel_k(1, 0)
    with assert_raises(error=SpecialFunctionError.overflow(11)):
        _ = cyl_bessel_i_many[8](2, xs)
    data[8] = nan[.float64]()
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(7)):
        _ = cyl_bessel_k_many[4](1, data[1:])


def test_scaled_boundary() raises:
    # exp(x)K_(3/2)(x)=sqrt(pi/(2*x))*(1+1/x).
    near(cyl_bessel_k[True](1.5, 3.649468216780418e-206), Float64.max_finite)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = cyl_bessel_k[True](1.5, 3.6494682167804174e-206)
    near(cyl_bessel_k(4.75, 3.9693054899342996e-65), Float64.max_finite)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = cyl_bessel_k(4.75, 3.9693054899342988e-65)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
