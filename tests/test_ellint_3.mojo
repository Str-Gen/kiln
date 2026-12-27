from std.collections import ImmSpan
from std.math import atan, nan, nextafter, pi, sqrt, tan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ellint_1,
    ellint_3,
    ellint_3_many,
    SpecialFunctionError,
)
from elliptic_model import integrate, near


def test_complete_and_partial() raises:
    for i in range(9):
        var k = Float64(i) / 11
        for v in [Float64(-23), -2, 0, 0.75]:
            near(ellint_3(k, v), integrate(3, k, v, pi / 2))
            for phi in [Float64(0.125), -0.7, 1.25, 4.125, 7.625]:
                near(ellint_3(-k, v, phi), integrate(3, k, v, phi))
        near(ellint_3(k, 0), ellint_1(k))
        near(ellint_3(k, 2, 0.5), integrate(3, k, 2, 0.5))
    near(ellint_3(2, -100, 0.33), integrate(3, 2, -100, 0.33))
    near(ellint_3(1, -100, 0.75), integrate(3, 1, -100, 0.75))
    near(ellint_3(0, 1, 0.875), tan(Float64(0.875)))
    for v in [
        Float64(-1e308),
        -1e27,
        -100,
        -2,
        0.5,
        nextafter(Float64(1), Float64(0)),
    ]:
        var root = sqrt(1 - v)
        near(ellint_3(0, v), pi / (2 * root))
        near(ellint_3(0, v, 0.8), atan(root * tan(Float64(0.8))) / root)


def test_batches_and_poles() raises:
    var k: List[Float64] = [
        0,
        0,
        0.5,
        -0.5,
        0.9,
        0.98,
        1e-210,
        1e-6,
        0.62,
        0.77,
        0.2,
    ]
    var p: List[Float64] = [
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
    var v: List[Float64] = [
        0,
        0.2,
        -1,
        -1e200,
        0.99,
        -10,
        0.8,
        0.75,
        0.5,
        0.2,
        0,
    ]
    comptime for w in [1, 2, 4, 8]:
        for n in range(len(k)):
            var a = ImmSpan(k)[1 : 1 + n]
            var b = ImmSpan(v)[1 : 1 + n]
            var c = ImmSpan(p)[1 : 1 + n]
            var whole = ellint_3_many[w](a, b)
            var part = ellint_3_many[w](a, b, c)
            assert_equal(len(part), n)
            for i in range(n):
                near(whole[i], ellint_3(a[i], b[i]))
                near(part[i], ellint_3(a[i], b[i], c[i]))
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = ellint_3(0, 2, pi)
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = ellint_3(0.5, 1)
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = ellint_3(1, 0, 2)
    v[6] = 2
    p[7] = nan[.float64]()
    with assert_raises(error=SpecialFunctionError.pole(6)):
        _ = ellint_3_many[8](k, v, p)
    with assert_raises(error=SpecialFunctionError.length_mismatch()):
        _ = ellint_3_many[8](k, v, ImmSpan(p)[1:])


def test_reciprocal_complement() raises:
    # Very close to the turning point for a modulus just over one.
    # The reference uses 210 decimal digits with exact binary64 inputs.
    var k = Float64(1.0000000037252903)
    var a = Float64(1.5707100100491194)
    near(ellint_3(k, -128, a), 0.21331662041791938)
    near(ellint_3(k, -128, -a), -0.21331662041791938)
    near(ellint_3(0, 0, Float64.max_finite), Float64.max_finite)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = ellint_3(k, -128, 1.570711)
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = ellint_3(0.5, 2, 0.8)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
