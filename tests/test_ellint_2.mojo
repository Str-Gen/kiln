from std.collections import ImmSpan
from std.math import nan, nextafter, pi, sin, sqrt
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ellint_1,
    ellint_2,
    ellint_2_many,
    SpecialFunctionError,
)
from elliptic_model import integrate, near


def test_legendre_relation_and_integrals() raises:
    for i in range(1, 16):
        var k = Float64(i) / 16
        var other = sqrt((1 - k) * (1 + k))
        var a = ellint_1(k)
        var b = ellint_1(other)
        near(a * ellint_2(other) + b * (ellint_2(k) - a), pi / 2)
        near(ellint_2(k), integrate(2, k, 0, pi / 2))
        for phi in [Float64(0.125), -0.7, 1.25, 4.125, 7.625]:
            near(ellint_2(-k, phi), integrate(2, k, 0, phi))
    near(ellint_2(3, 0.25), integrate(2, 3, 0, 0.25))
    near(ellint_2(1), 1)
    near(ellint_2(1, pi), 2)
    near(ellint_2(-1, pi + 0.125), 2 + sin(Float64(0.125)))
    near(ellint_2(-1, -1e306), -1e306 * (2 / pi))
    near(ellint_2(nextafter(Float64(1), Float64(0))), 1)


def test_batches_and_errors() raises:
    var k: List[Float64] = [
        0,
        0,
        0.5,
        -1,
        0.9,
        0.98,
        1e-210,
        1e-6,
        0.62,
        1,
        0.2,
    ]
    var phi: List[Float64] = [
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
            var b = ImmSpan(phi)[1 : 1 + n]
            var whole = ellint_2_many[w](a)
            var part = ellint_2_many[w](a, b)
            assert_equal(len(part), n)
            for i in range(n):
                near(whole[i], ellint_2(a[i]))
                near(part[i], ellint_2(a[i], b[i]))
    k[9] = 1.01
    with assert_raises(error=SpecialFunctionError.domain(9)):
        _ = ellint_2_many[8](k)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = ellint_2(2, 1.5)
    k[7] = nan[.float64]()
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(7)):
        _ = ellint_2_many[4](k, phi)
    with assert_raises(error=SpecialFunctionError.length_mismatch()):
        _ = ellint_2_many[8](k, ImmSpan(phi)[1:])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
