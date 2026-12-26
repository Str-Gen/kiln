from std.collections import ImmSpan
from std.math import cos, cosh, inf, nan, pi, sin, sqrt, tanh
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ellint_1,
    jacobi_elliptic,
    jacobi_elliptic_many,
    SpecialFunctionError,
)
from elliptic_model import integrate, near


def test_angle_inverse_and_periods() raises:
    for i in range(1, 15):
        var k = Float64(i) / 16
        var half = 2 * ellint_1(k)
        for t in range(-12, 13):
            var phi = Float64(t) / 8
            var u = integrate(1, k, 0, phi)
            var a = jacobi_elliptic(k, u)
            near(a.sn, sin(phi), jacobi=True)
            near(a.cn, cos(phi), jacobi=True)
            near(a.dn, sqrt(1 - (k * sin(phi)) ** 2), jacobi=True)
            var b = jacobi_elliptic(k, u + half)
            near(b.sn, -a.sn, jacobi=True)
            near(b.cn, -a.cn, jacobi=True)
            near(b.dn, a.dn, jacobi=True)
            var c = jacobi_elliptic(1 / k, u * k)
            near(c.sn, k * a.sn, jacobi=True)
            near(c.cn, a.dn, jacobi=True)
            near(c.dn, a.cn, jacobi=True)


def test_limits() raises:
    for u in [Float64(-27), -3, -0.125, 0, 1e-300, 0.1, 5, 27, 700]:
        var ordinary = jacobi_elliptic(0, u)
        near(ordinary.sn, sin(u), jacobi=True)
        near(ordinary.cn, cos(u), jacobi=True)
        assert_equal(ordinary.dn, Float64(1))
        var limit = jacobi_elliptic(1, u)
        near(limit.sn, tanh(u), jacobi=True)
        near(limit.cn, 1 / cosh(u))
        near(limit.dn, limit.cn)


def test_mixed_groups() raises:
    var k: List[Float64] = [
        0,
        0,
        0.5,
        1,
        0.9,
        0.98,
        1e-210,
        1e-6,
        1.5,
        1e150,
        0.2,
    ]
    var u: List[Float64] = [
        0,
        0,
        -0.5,
        -0.1,
        pi / 2,
        1.5,
        1.6,
        1e30,
        -pi,
        2.4,
        1e-30,
    ]
    comptime for w in [1, 2, 4, 8]:
        for n in range(len(k)):
            var a = ImmSpan(k)[1 : 1 + n]
            var b = ImmSpan(u)[1 : 1 + n]
            var values = jacobi_elliptic_many[w](a, b)
            assert_equal(len(values), n)
            for i in range(n):
                var point = jacobi_elliptic(a[i], b[i])
                near(values[i].sn, point.sn, jacobi=True)
                near(values[i].cn, point.cn, jacobi=True)
                near(values[i].dn, point.dn, jacobi=True)
                near(point.sn**2 + point.cn**2, 1)
                near((a[i] * point.sn) ** 2 + point.dn**2, 1)
    k[6] = -1
    u[7] = inf[.float64]()
    with assert_raises(error=SpecialFunctionError.domain(6)):
        _ = jacobi_elliptic_many[8](k, u)
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = jacobi_elliptic(1, nan[.float64]())
    with assert_raises(error=SpecialFunctionError.length_mismatch()):
        _ = jacobi_elliptic_many[8](k, ImmSpan(u)[1:])


def test_extreme_phase() raises:
    # Boost.Math, 750 decimal digits, period reduced before evaluation.
    var hi = Float64.max_finite
    var a = jacobi_elliptic(0.5, hi)
    near(a.sn, 0.8197474052056426, jacobi=True)
    near(a.cn, 0.57272523225244398, jacobi=True)
    near(a.dn, 0.91214228490661142, jacobi=True)
    var b = jacobi_elliptic(hi, hi)
    near(b.sn, -4.0963183402465875e-309)
    near(b.cn, 1, jacobi=True)
    near(b.dn, 0.67655474849085295, jacobi=True)
    var c = jacobi_elliptic(1.0000000000000002, -hi)
    near(c.sn, -0.99999999999996425, jacobi=True)
    near(c.cn, 2.6725619878444118e-7, jacobi=True)
    near(c.dn, 2.664240728216178e-7, jacobi=True)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
