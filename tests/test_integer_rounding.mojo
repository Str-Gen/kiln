"""Round in the source precision and check exact destination intervals."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import trunc, round, ceil, floor, nextafter, nan, inf
from datastructures import (
    NumericConversionError,
    IntegerRounding,
    Truncate,
    RoundEven,
    RoundUp,
    RoundDown,
    checked_cast,
    checked_cast_many,
    cast_lanes,
)


def _dyad[P: IntegerRounding, d: DType]() raises:
    comptime T = Scalar[d]
    var src = List[T]()
    var expected = List[Int16]()
    for k in range(-2064, 2065):
        var x = T(k) / 8
        src.append(x)
        var q = k // 8
        var r = k - 8 * q
        var result = q
        comptime if P == RoundEven:
            result += Int(r > 4 or (r == 4 and q % 2 != 0))
            assert_equal(round(x), T(result))
        elif P == RoundUp:
            result += Int(r != 0)
            assert_equal(ceil(x), T(result))
        elif P == Truncate:
            result += Int(k < 0 and r != 0)
            assert_equal(trunc(x), T(result))
        else:
            assert_equal(floor(x), T(result))
        expected.append(Int16(result))
        var single = cast_lanes[.int8, P](x)
        assert_equal(single.below, result < -128)
        assert_equal(single.above, result > 127)
        if -128 <= result and result <= 127:
            assert_equal(single.values, Int8(result))
        else:
            assert_equal(single.values, Int8(0))
    comptime for w in [1, 2, 4, 8, 16]:
        var got = checked_cast_many[.int16, w, P](src[2:])
        assert_equal(len(got), len(expected) - 2)
        for i in range(len(got)):
            assert_equal(got[i], expected[i + 2])


def test_independent_policies() raises:
    comptime for d in [DType.float32, DType.float64]:
        _dyad[Truncate, d]()
        _dyad[RoundEven, d]()
        _dyad[RoundDown, d]()
        _dyad[RoundUp, d]()


def test_bounds_after_rounding() raises:
    assert_equal(checked_cast[.uint8](Float32(-0.875)), UInt8(0))
    assert_equal(checked_cast[.uint8, RoundEven](Float64(-0.5)), UInt8(0))
    assert_equal(checked_cast[.int8, RoundEven](Float64(-128.5)), Int8(-128))
    assert_equal(checked_cast[.int8, RoundDown](Float64(127.875)), Int8.max)
    with assert_raises(error=NumericConversionError.negative_overflow(0)):
        _ = checked_cast[.uint8, RoundDown](Float32(-0.125))
    with assert_raises(error=NumericConversionError.positive_overflow(0)):
        _ = checked_cast[.int8, RoundEven](Float64(127.5))
    with assert_raises(error=NumericConversionError.positive_overflow(0)):
        _ = checked_cast[.uint8, RoundUp](Float64(255.00001))
    assert_equal(checked_cast[.int16, RoundUp](Float64(5e-324)), Int16(1))
    assert_equal(checked_cast[.int16, RoundDown](Float64(-5e-324)), Int16(-1))
    assert_equal(checked_cast[.uint64, RoundEven](Float64(-0.0)), UInt64(0))


def test_exact_powers_and_neighbors() raises:
    var sign = Float64(9223372036854775808)
    var full = sign * 2
    var prev = nextafter(sign, Float64(0))
    var last = nextafter(full, Float64(0))
    assert_equal(checked_cast[.int64](-sign), Int64.min)
    assert_equal(checked_cast[.int64](prev), Int64.max - 1023)
    assert_equal(checked_cast[.uint64](last), UInt64.max - 2047)
    assert_equal(checked_cast[.uint64](sign), UInt64(1) << 63)
    with assert_raises(error=NumericConversionError.positive_overflow(0)):
        _ = checked_cast[.int64](sign)
    with assert_raises(error=NumericConversionError.negative_overflow(0)):
        _ = checked_cast[.int64](nextafter(-sign, -full))
    with assert_raises(error=NumericConversionError.positive_overflow(0)):
        _ = checked_cast[.uint64](full)
    var limit = Float32(4294967296)
    assert_equal(
        checked_cast[.uint32](nextafter(limit, Float32(0))), UInt32.max - 255
    )
    with assert_raises(error=NumericConversionError.positive_overflow(0)):
        _ = checked_cast[.uint32](limit)


def test_nonfinite_and_mask_order() raises:
    var a = inf[.float64]()
    var b = nan[.float64]()
    var v = SIMD[.float64, 8](-a, a, 3.5, b, 1e40, -9, -0.5, 2)
    var live = SIMD[.bool, 8](False, True, True, True, True, True, True, False)
    var g = cast_lanes[.uint8, RoundEven](v, live)
    assert_equal(g.values, SIMD[.uint8, 8](0, 0, 4, 0, 0, 0, 0, 0))
    for j in range(8):
        assert_equal(g.nonfinite[j], j == 1 or j == 3)
        assert_equal(g.above[j], j == 4)
        assert_equal(g.below[j], j == 5)
    var src: List[Float64] = [
        1,
        2.1,
        3.9,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        b,
        -4,
        300,
        a,
        -a,
    ]
    comptime for w in [1, 2, 4, 8, 16]:
        with assert_raises(error=NumericConversionError.nonfinite(9)):
            _ = checked_cast_many[.uint8, w](src[1:])
        with assert_raises(error=NumericConversionError.negative_overflow(0)):
            _ = checked_cast_many[.uint8, w](src[11:])
        with assert_raises(error=NumericConversionError.positive_overflow(0)):
            _ = checked_cast_many[.uint8, w](src[12:])
        with assert_raises(error=NumericConversionError.nonfinite(0)):
            _ = checked_cast_many[.uint8, w](src[14:])


struct _AwayFromZero(IntegerRounding):
    @staticmethod
    def apply[d: DType, w: Int](x: SIMD[d, w]) -> SIMD[d, w]:
        return x.lt(0).select(floor(x), ceil(x))


def test_user_rounding() raises:
    var v: List[Float64] = [-1.25, -0.01, -0.0, 0.125, 2.5]
    var expected: List[Int8] = [-2, -1, 0, 1, 3]
    assert_equal(checked_cast_many[.int8, 4, _AwayFromZero](v), expected)


def _first_error[P: IntegerRounding]() raises:
    var values = List[Float64](length=37, fill=17.125)
    for i in range(35):
        values[i + 2] = nan[.float64]()
        comptime for w in [1, 2, 4, 8, 16]:
            values[i + 1] = -1.5
            with assert_raises(
                error=NumericConversionError.negative_overflow(i)
            ):
                _ = checked_cast_many[.uint8, w, P](values[1:])
            values[i + 1] = Float64.max_finite
            with assert_raises(
                error=NumericConversionError.positive_overflow(i)
            ):
                _ = checked_cast_many[.uint8, w, P](values[1:])
            values[i + 1] = -inf[.float64]()
            with assert_raises(error=NumericConversionError.nonfinite(i)):
                _ = checked_cast_many[.uint8, w, P](values[1:])
            values[i + 1] = 17.125
            with assert_raises(error=NumericConversionError.nonfinite(i + 1)):
                _ = checked_cast_many[.uint8, w, P](values[1:])
        values[i + 2] = 17.125


def test_each_error_at_each_position() raises:
    _first_error[Truncate]()
    _first_error[RoundUp]()
    _first_error[RoundEven]()
    _first_error[RoundDown]()
    _first_error[_AwayFromZero]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
