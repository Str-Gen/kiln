"""Derivative identities, limits and linear combinations of cylinder solutions."""

from std.math import abs, pi, nan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    cyl_bessel_j,
    cyl_neumann,
    cyl_bessel_i,
    cyl_bessel_k,
    cyl_bessel_j_prime,
    cyl_neumann_prime,
    cyl_bessel_i_prime,
    cyl_bessel_k_prime,
    cyl_bessel_j_prime_many,
    cyl_neumann_prime_many,
    cyl_bessel_i_prime_many,
    cyl_bessel_k_prime_many,
    BesselCombination,
    cylinder,
    cylinder_many,
    SpecialFunctionError,
)
from wave_model import near


def test_symmetric_order_identity() raises:
    for v in [-3.0, -0.75, -0.5, -0.125, 0.0, 0.25, 1.25, 5.75, 22.0]:
        for x in [
            0.0625,
            0.75,
            1.875,
            2.0,
            2.0625,
            5.0,
            13.25,
            24.0,
            36.5,
            118.0,
        ]:
            var j = cyl_bessel_j_prime(v, x)
            var y = cyl_neumann_prime(v, x)
            var a = cyl_bessel_i_prime(v, x)
            var b = cyl_bessel_k_prime(v, x)
            near(
                2 * j,
                cyl_bessel_j(v - 1, x) - cyl_bessel_j(v + 1, x),
                abs(cyl_bessel_j(v, x)),
            )
            near(
                2 * y,
                cyl_neumann(v - 1, x) - cyl_neumann(v + 1, x),
                abs(cyl_neumann(v, x)),
            )
            near(
                2 * a,
                cyl_bessel_i(v - 1, x) + cyl_bessel_i(v + 1, x),
                abs(cyl_bessel_i(v, x)),
            )
            near(-2 * b, cyl_bessel_k(v - 1, x) + cyl_bessel_k(v + 1, x))
            if v >= 0:
                near(
                    (cyl_bessel_j(v, x) * y - j * cyl_neumann(v, x)) * x,
                    2 / Float64(pi),
                )
                near((cyl_bessel_i(v, x) * b - a * cyl_bessel_k(v, x)) * x, -1)


def test_origin_and_parity() raises:
    assert_equal(cyl_bessel_j_prime(0, 0), 0)
    assert_equal(cyl_bessel_j_prime(1, 0), 0.5)
    assert_equal(cyl_bessel_j_prime(-1, 0), -0.5)
    assert_equal(cyl_bessel_i_prime(-1, 0), 0.5)
    assert_equal(cyl_bessel_i_prime(1.25, 0), 0)
    assert_equal(cyl_bessel_j_prime(2, 0), 0)
    near(cyl_bessel_j_prime(0, 1e-201), -5e-202)
    near(cyl_bessel_i_prime(0, 1e-201), 5e-202)
    for n in range(6):
        var v = Float64(n)
        var s = Float64(2 * (n % 2) - 1)
        near(cyl_bessel_j_prime(v, -2.5), s * cyl_bessel_j_prime(v, 2.5))
        near(cyl_bessel_i_prime(v, -2.5), s * cyl_bessel_i_prime(v, 2.5))
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = cyl_bessel_j_prime(0.5, 0)


@fieldwise_init
struct _Mix[b: Bool](BesselCombination, Copyable):
    comptime modified = Self.b
    var a: Float64
    var b_: Float64

    def weights(self) -> Tuple[Float64, Float64]:
        return self.a, self.b_


def test_solution_policy() raises:
    var xs: List[Float64] = [0.2, 0.5, 0.625, 1, 2.25, 4, 8, 11, 30]
    var m = _Mix[False](2, -1)
    var z = cylinder_many[4](0.25, xs, m)
    var f = cylinder_many[4, True](0.25, xs, m)
    for i in range(len(xs)):
        var x = xs[i]
        near(z[i], 2 * cyl_bessel_j(0.25, x) - cyl_neumann(0.25, x), 1)
        near(
            f[i],
            2 * cyl_bessel_j_prime(0.25, x) - cyl_neumann_prime(0.25, x),
            1,
        )
        near(
            cylinder(0.25, x, _Mix[True](1, 2)),
            cyl_bessel_i(0.25, x) + 2 * cyl_bessel_k(0.25, x),
        )
    near(cylinder(0, 750, _Mix[True](0, 1)), cyl_bessel_k(0, 750))
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = cylinder(0, 1, _Mix[False](nan[.float64](), 1))


def test_batches_and_errors() raises:
    var a: List[Float64] = [
        -1,
        0.125,
        1.25,
        1.995,
        2,
        2.1,
        4,
        9,
        24,
        51,
        127,
        244,
    ]
    var xs = a[1:]
    comptime for w in [1, 2, 4, 8]:
        var j = cyl_bessel_j_prime_many[w](1.25, xs)
        var y = cyl_neumann_prime_many[w](1.25, xs)
        var b = cyl_bessel_i_prime_many[w](1.25, xs)
        var c = cyl_bessel_k_prime_many[w](1.25, xs)
        for i in range(len(xs)):
            near(j[i], cyl_bessel_j_prime(1.25, xs[i]))
            near(y[i], cyl_neumann_prime(1.25, xs[i]))
            near(b[i], cyl_bessel_i_prime(1.25, xs[i]))
            near(c[i], cyl_bessel_k_prime(1.25, xs[i]))
    a[6] = 0
    a[7] = -1
    with assert_raises(error=SpecialFunctionError.pole(5)):
        _ = cyl_neumann_prime_many[4](1.25, a[1:])


def test_singular_companion_and_small_orders() raises:
    # At tiny x the companion slopes Y' and K' overflow while both
    # recessive slopes are finite. A zero coefficient must discard them.
    var x: List[Float64] = [1e-110, 1e-101, 1e-150, 1e-106, 1e-115, 1e-200]
    comptime for w in [1, 2, 4, 8]:
        var j = cyl_bessel_j_prime_many[w](2, x)
        var a = cyl_bessel_i_prime_many[w](-2, x)
        for i in range(len(x)):
            near(j[i], x[i] / 4)
            near(a[i], x[i] / 4)
    near(cylinder[True](2, 1e-110, _Mix[False](0, 1e-300)), 8e30 / Float64(pi))
    near(cylinder[True](2, 1e-110, _Mix[True](0, 1e-300)), -4e30)
    var d = Float64(5e-324)
    for k in range(1, 37):
        var v = Float64(k) * d
        near(cyl_bessel_j_prime(-v, d), -Float64(k))
        near(cyl_bessel_i_prime(-v, d), -Float64(k))
        near(cyl_bessel_j_prime(v, d), Float64(k))
        near(cyl_bessel_i_prime(v, d), Float64(k))


def test_extreme_mixing_coefficients() raises:
    # Reflection rotates these two coefficients through pi/4, so
    # their sum times cos(pi/4) is larger than the largest Float64.
    var big = Float64.max_finite
    var u = cylinder(-0.25, 12.5, _Mix[False](1, 1))
    near(cylinder(-0.25, 12.5, _Mix[False](big, big)), big * u)
    var q = cylinder(-0.25, 1.25, _Mix[True](0.01, 1))
    near(cylinder(-0.25, 1.25, _Mix[True](big * 0.01, big)), big * q)


def test_slope_boundary() raises:
    # Leading singular slopes at adjacent representable points.
    near(cyl_neumann_prime(0.5, 1.7013604669920164e-206), Float64.max_finite)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = cyl_neumann_prime(0.5, 1.7013604669920162e-206)
    near(cyl_bessel_k_prime(2.25, 2.4730125648378466e-95), -Float64.max_finite)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = cyl_bessel_k_prime(2.25, 2.4730125648378463e-95)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
