from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import WideIntegerError, checked_multiply_add
from wide_model import check_lanes, check_sum


def test_carry_out_and_last_bit() raises:
    var half = UInt128(1) << 64
    var top = UInt128.max
    assert_equal(checked_multiply_add(half - 1, half + 1, UInt128(0)), top)
    with assert_raises[WideIntegerError]():
        _ = checked_multiply_add(half - 1, half + 1, UInt128(1))
    with assert_raises[WideIntegerError]():
        _ = checked_multiply_add(half, half, UInt128(0))
    assert_equal(checked_multiply_add(top, UInt128(0), top), top)


def test_partial_products() raises:
    var half = UInt128(1) << 64
    var high = UInt128(1) << 127
    var v: List[UInt128] = [
        0,
        1,
        2,
        3,
        half - 1,
        half,
        half + 1,
        high - 1,
        high,
        high + 1,
        UInt128.max - 1,
        UInt128.max,
    ]
    for x in v:
        for y in v:
            for z in v:
                check_sum(x, y, z)


def test_atomic_groups() raises:
    comptime for k in range(5):
        check_lanes[.uint128, 1 << k]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
