from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import inf, nextafter
from datastructures import pow1p, pow1p_many, SpecialFunctionError


def test_lost_increment() raises:
    assert_true(abs(pow1p(1e-20, 1e20) - 2.718281828459045) < 1e-15)
    assert_true(abs(pow1p(-1e-16, 1e16) - 0.36787944117144233) < 3e-16)
    assert_true(abs(pow1p(1e-30, 1e31) - 22026.465794806725) < 6e-11)
    assert_equal(pow1p(-1, 0), 1.0)
    assert_equal(pow1p(-1, 0.5), 0.0)
    assert_equal(pow1p(-3, 3), -8.0)
    assert_equal(pow1p(-3, -2), 0.25)
    assert_equal(pow1p(-2, 9007199254740991.0), -1.0)
    assert_equal(pow1p(-2, -9007199254740992.0), 1.0)
    var hi = nextafter(Float64(-1), Float64(0))
    assert_equal(pow1p(hi, 1), 1 + hi)
    assert_equal(pow1p(1, -1074), Float64(5e-324))
    assert_equal(pow1p(-3, -1073), -Float64(1e-323))
    assert_true(abs(pow1p(-0.5, -1023) / 8.98846567431158e307 - 1) < 2e-13)
    assert_equal(pow1p(0, Float64.max_finite), 1.0)


def test_integer_model() raises:
    var x = List[Float64]()
    var y = List[Float64]()
    for k in range(131):
        x.append(Float64(k - 64) / 16)
        y.append(Float64(k % 9))
    comptime for w in [1, 2, 4, 8]:
        var result = pow1p_many[w](x, y)
        for i in range(len(x)):
            var model = Float64(1)
            for _ in range(Int(y[i])):
                model *= 1 + x[i]
            assert_true(abs(result[i] - model) <= 5e-15 * abs(model))


def test_invalid() raises:
    with assert_raises(error=SpecialFunctionError.pole(0)):
        _ = pow1p(-1, -1)
    with assert_raises(error=SpecialFunctionError.domain(0)):
        _ = pow1p(-2, 2.5)
    with assert_raises(error=SpecialFunctionError.overflow(0)):
        _ = pow1p(1, 1024)
    with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
        _ = pow1p(0, inf[.float64]())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
