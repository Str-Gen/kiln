from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import isfinite, nan, copysign
from datastructures import sqrt1pm1, sqrt1pm1_many, SpecialFunctionError


def test_rationalized_identity() raises:
    var x: List[Float64] = [-1, 0, 1e-20, -1e-20, 3, 15, 99, 1e-300, 1e300]
    for i in range(129):
        x.append(Float64(i) / 64 - 1)
    comptime for w in [1, 2, 4, 8]:
        var diff = sqrt1pm1_many[w](x)
        for i in range(len(x)):
            assert_true(
                abs(diff[i] * (2 + diff[i]) - x[i]) <= 7e-16 * abs(x[i])
            )
    assert_equal(sqrt1pm1(-1), -1.0)
    assert_equal(sqrt1pm1(1e-20), 5e-21)
    assert_equal(sqrt1pm1(-1e-20), -5e-21)
    assert_equal(copysign(Float64(1), sqrt1pm1(-0.0)), -1.0)
    assert_true(isfinite(sqrt1pm1(Float64.max_finite)))


def test_first_failure() raises:
    var x: List[Float64] = [3, 0, -1, -2, nan[.float64]()]
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SpecialFunctionError.domain(3)):
            _ = sqrt1pm1_many[w](x)
        with assert_raises(error=SpecialFunctionError.nonfinite_argument(0)):
            _ = sqrt1pm1_many[w](x[4:])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
