from std.collections import ImmSpan
from std.math import inf, nan, nextafter, pi, sqrt, atanh, sin
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import ellint_1, ellint_1_many, SpecialFunctionError
from elliptic_model import integrate, near


def test_angle_model() raises:
    for i in range(13):
        var k = Float64(i) / 16
        near(ellint_1(k), integrate(1, k, 0, pi / 2))
        for phi in [Float64(0.125), -0.7, 1.25, 4.125, 7.625]:
            near(ellint_1(-k, phi), integrate(1, k, 0, phi))
            near(ellint_1(k, phi + 2 * pi), 4 * ellint_1(k) + ellint_1(k, phi))
    near(ellint_1(2, 0.25), integrate(1, 2, 0, 0.25))
    near(ellint_1(1, 0.75), atanh(sin(Float64(0.75))))
    near(ellint_1(0.5, 1e280), ellint_1(0.5) * (2 / pi) * 1e280)
    near(ellint_1(1e308, 1e-310), 1.0000166674167112e-310)
    near(ellint_1(0.75, 4.9406564584124654e-324), 4.9406564584124654e-324)
    near(ellint_1(nextafter(Float64(1), Float64(0))), 19.40812105567847)


def test_batches_and_errors() raises:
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
            var whole = ellint_1_many[w](a)
            var part = ellint_1_many[w](a, b)
            assert_equal(len(part), n)
            for i in range(n):
                near(whole[i], ellint_1(a[i]))
                near(part[i], ellint_1(a[i], b[i]))
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = ellint_1(-1)
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = ellint_1(1, pi / 2)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = ellint_1(2, pi)
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = ellint_1(2, inf[.float64]())
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = ellint_1(0.75, Float64.max_finite)
    k[5] = 2
    k[6] = nan[.float64]()
    with assert_raises(error=SpecialFunctionError.domain(5)):
        _ = ellint_1_many[8](k, phi)
    with assert_raises(error=SpecialFunctionError.length_mismatch()):
        _ = ellint_1_many[8](k, ImmSpan(phi)[1:])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
