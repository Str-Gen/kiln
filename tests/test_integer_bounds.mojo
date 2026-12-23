from std.bit import log2_floor, log2_ceil, next_power_of_two
from std.sys import bit_width_of
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import checked_integer_log2, power_of_two_bounds


def _check[dtype: DType]() raises:
    comptime top = bit_width_of[dtype]() - 1 - Int(dtype.is_signed())
    for i in range(1, 128):
        var value = Scalar[dtype](i)
        var floor = 0
        var lower = UInt64(1)
        while lower <= UInt64(i) // 2:
            lower *= 2
            floor += 1
        var upper = lower if lower == UInt64(i) else lower * 2
        assert_equal(checked_integer_log2(value), floor)
        assert_equal(checked_integer_log2(value), Int(log2_floor(value)))
        if upper <= (UInt64(1) << UInt64(top)):
            var (lo, hi) = power_of_two_bounds(value)
            assert_equal(UInt64(lo), lower)
            assert_equal(UInt64(hi), upper)
            assert_equal(hi, next_power_of_two(value))
            assert_equal(hi, Scalar[dtype](1) << log2_ceil(value))
        else:
            with assert_raises():
                _ = power_of_two_bounds(value)
    for exponent in range(top + 1):
        var p = Scalar[dtype](UInt64(1) << UInt64(exponent))
        assert_equal(checked_integer_log2(p), exponent)
        var (lo, hi) = power_of_two_bounds(p)
        assert_equal(lo, p)
        assert_equal(hi, p)
        if exponent > 0:
            assert_equal(checked_integer_log2(p - 1), exponent - 1)
        if exponent < top:
            assert_equal(
                checked_integer_log2(p + 1), exponent if exponent > 0 else 1
            )
    var largest = Scalar[dtype](UInt64(1) << UInt64(top))
    with assert_raises():
        _ = power_of_two_bounds(largest + 1)
    with assert_raises():
        _ = checked_integer_log2(Scalar[dtype](0))
    with assert_raises():
        _ = power_of_two_bounds(Scalar[dtype](0))
    comptime if dtype.is_signed():
        with assert_raises():
            _ = checked_integer_log2(Scalar[dtype](-1))
        with assert_raises():
            _ = power_of_two_bounds(Scalar[dtype].min)


def test_integer_types() raises:
    _check[.int8]()
    _check[.uint8]()
    _check[.int16]()
    _check[.uint16]()
    _check[.int32]()
    _check[.uint32]()
    _check[.int64]()
    _check[.uint64]()
    _check[.int]()
    _check[.uint]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
