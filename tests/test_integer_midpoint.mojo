from std.testing import TestSuite, assert_equal, assert_true
from datastructures import BigInt, integer_midpoint
from test_saturating_arithmetic import _exact


def check[d: DType](a: Scalar[d], b: Scalar[d]) raises:
    var left = _exact(a)
    var right = _exact(b)
    var step, _ = (right - left).div_rem(BigInt(2))
    assert_equal(_exact(integer_midpoint(a, b)), left + step)


def test_direction_and_extremes() raises:
    var values: List[Int128] = [
        Int128.min,
        Int128.min + 1,
        -2,
        -1,
        0,
        1,
        2,
        Int128.max - 1,
        Int128.max,
    ]
    for x in values:
        for y in values:
            check(x, y)
            check(UInt128(x), UInt128(y))
    assert_true(integer_midpoint(Int128.min, Int128.max) == -1)
    assert_true(integer_midpoint(Int128.max, Int128.min) == 0)


def test_every_bit_and_reversal() raises:
    var value = UInt128(1)
    for i in range(128):
        var x = (UInt128(1) << UInt128(i)) | value
        check(x, ~x)
        check(~x, x)
        check(Int128(x), Int128(~x))
        check(Int128(~x), Int128(x))
        value = value * 6364136223846793005 + 1442695040888963407


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
