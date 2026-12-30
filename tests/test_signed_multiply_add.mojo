from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import WideIntegerError, checked_multiply_add
from wide_model import check_lanes, check_sum


def test_cancellation_across_the_signed_limit() raises:
    var low = Int128.min
    var top = Int128.max
    assert_equal(checked_multiply_add(low, Int128(-1), low), Int128(0))
    assert_equal(checked_multiply_add(top, Int128(2), low), top - 1)
    assert_equal(checked_multiply_add(low + 1, Int128(2), top - 1), low)
    with assert_raises[WideIntegerError]():
        _ = checked_multiply_add(low, Int128(2), top)
    with assert_raises[WideIntegerError]():
        _ = checked_multiply_add(low, Int128(-2), low)


def test_mixed_sign_cancellation() raises:
    comptime V = SIMD[.int128, 4]
    var x = V(Int128.max, Int128.min, Int128.min, Int128.min + 1)
    var y = V(2, -1, 1, 2)
    var z = V(Int128.min, Int128.min, Int128.max, Int128.max - 1)
    assert_equal(
        checked_multiply_add(x, y, z), V(Int128.max - 1, 0, -1, Int128.min)
    )
    z[3] -= 1
    with assert_raises[WideIntegerError]():
        _ = checked_multiply_add(x, y, z)


def test_limb_carries_and_signs() raises:
    var half = Int128(1) << 64
    var v: List[Int128] = [
        Int128.min,
        Int128.min + 1,
        -half - 1,
        -half,
        -half + 1,
        -3,
        -2,
        -1,
        0,
        1,
        2,
        3,
        half - 1,
        half,
        half + 1,
        Int128.max - 1,
        Int128.max,
    ]
    for x in v:
        for y in v:
            for z in v:
                check_sum(x, y, z)


def test_atomic_groups() raises:
    comptime for k in range(5):
        check_lanes[.int128, 1 << k]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
