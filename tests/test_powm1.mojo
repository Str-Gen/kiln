from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nextafter, nan
from datastructures import powm1, powm1_many, SpecialFunctionError


def test_small_changes() raises:
    assert_true(abs(powm1(2, 1e-20) - 6.931471805599452e-21) < 2e-36)
    assert_true(abs(powm1(2, -1e-20) + 6.931471805599452e-21) < 2e-36)
    var hi = nextafter(Float64(1), Float64(2))
    var lo = nextafter(Float64(1), Float64(0))
    assert_true(abs(powm1(hi, 0.5) - 1.1102230246251565e-16) < 3e-32)
    assert_true(abs(powm1(lo, 0.5) + 5.551115123125783e-17) < 3e-32)
    assert_equal(powm1(Float64.max_finite, 1), Float64.max_finite)
    assert_equal(powm1(1, Float64.max_finite), 0.0)
    assert_true(abs(powm1(1e-300, -1) / 1e300 - 1) < 2e-13)
    assert_true(
        abs(powm1(Float64(5e-324), 1e-10) + 7.44440044211831e-8) < 2e-21
    )


def test_integral_and_zero() raises:
    assert_equal(powm1(0, 0), 0.0)
    assert_equal(powm1(0, 0.5), -1.0)
    assert_equal(powm1(-2, 3), -9.0)
    assert_equal(powm1(-2, -3), -1.125)
    assert_equal(powm1(-1, 9007199254740991.0), -2.0)
    assert_equal(powm1(-1, 9007199254740992.0), 0.0)
    var x: List[Float64] = [-2, -1, -0.5, 0, 1, 1.5, 2, 4, 8]
    var y = List[Float64](length=len(x), fill=2)
    comptime for w in [1, 2, 4, 8]:
        var outp = powm1_many[w](x, y)
        for i in range(len(x)):
            assert_true(abs(outp[i] - (x[i] - 1) * (x[i] + 1)) < 2e-14)


def test_failures() raises:
    var x: List[Float64] = [2, 3, 4, 1, -1, 0, 2, nan[.float64]()]
    var y: List[Float64] = [3, 1, 2, 1, 0.5, -1, 2048, 1]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.domain(4)):
            _ = powm1_many[w](x, y)
        with assert_raises(error=SpecialFunctionError.pole(0)):
            _ = powm1_many[w](x[5:], y[5:])
        with assert_raises(error=SpecialFunctionError.overflow(0)):
            _ = powm1_many[w](x[6:], y[6:])
        with assert_raises(error=SpecialFunctionError.length_mismatch()):
            _ = powm1_many[w](x[2:], y)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
