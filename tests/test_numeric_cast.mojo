"""Exact integer conversions against widened bounds and SIMD.try_cast."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    NumericConversionError,
    checked_cast,
    checked_cast_many,
    cast_lanes,
)


def _check[
    source: DType, target: DType
](values: SIMD[source, 8]) raises where (
    source.is_integral() and target.is_integral()
):
    comptime T = Scalar[target]
    var lo = Int128(T.min)
    var hi = Int128(T.max)
    var r = cast_lanes[target](values)
    var valid = ~(r.above | r.below)
    var clean = valid.select(values, SIMD[source, 8](0))
    assert_equal(clean.try_cast[target](), r.values)
    if not valid.reduce_and():
        with assert_raises():
            _ = values.try_cast[target]()
    for j in range(8):
        var x = Int128(values[j])
        assert_equal(r.below[j], x < lo)
        assert_equal(r.above[j], x > hi)
        assert_true(not r.nonfinite[j])
        if lo <= x and x <= hi:
            assert_equal(Int128(r.values[j]), x)
        else:
            assert_equal(r.values[j], T(0))


def _pair[
    source: DType, target: DType
]() raises where source.is_integral() and target.is_integral():
    comptime S = Scalar[source]
    comptime T = Scalar[target]
    comptime V = SIMD[source, 8]
    var limits = V(S.min, S.min + 1, S.max - 1, S.max, S(0), S(1), S(2), S(42))
    _check[source, target](limits)
    # Candidates can wrap on conversion to the source. Compare
    # their actual values, including the neighbors of the target bounds.
    var lo = Int128(T.min)
    var hi = Int128(T.max)
    _check[source, target](
        V(
            S(lo - 1),
            S(lo),
            S(lo + 1),
            S(hi - 1),
            S(hi),
            S(hi + 1),
            S(Int128(-1)),
            S(0),
        )
    )
    comptime if source == DType.int8 or source == DType.uint8:
        for i in range(0, 256, 8):
            var x = V(0)
            for k in range(8):
                x[k] = S(i + k)
            _check[source, target](x)


def test_all_64_type_pairs() raises:
    comptime for source in [
        DType.int8,
        DType.uint8,
        DType.int16,
        DType.uint16,
        DType.int32,
        DType.uint32,
        DType.int64,
        DType.uint64,
    ]:
        comptime for target in [
            DType.int8,
            DType.uint8,
            DType.int16,
            DType.uint16,
            DType.int32,
            DType.uint32,
            DType.int64,
            DType.uint64,
        ]:
            comptime if source.is_integral() and target.is_integral():
                _pair[source, target]()
            else:
                comptime assert False, "non-integral test case"


def test_scalars_and_full_precision() raises:
    assert_equal(checked_cast[.int64](UInt64(Int64.max)), Int64.max)
    assert_equal(checked_cast[.uint64](UInt64.max), UInt64.max)
    assert_equal(checked_cast[.int32](Int64(Int32.min)), Int32.min)
    with assert_raises(error=NumericConversionError.negative_overflow(0)):
        _ = checked_cast[.uint64](Int8(-1))
    with assert_raises(error=NumericConversionError.positive_overflow(0)):
        _ = checked_cast[.int64](UInt64(Int64.max) + 1)
    with assert_raises(error=NumericConversionError.negative_overflow(0)):
        _ = checked_cast[.int8](Int32(-129))


def test_disabled_and_invalid_lanes_are_zero() raises:
    var x = SIMD[.int16, 8](-1, 256, 300, 120, 255, -2, 32, 1)
    for bits in range(256):
        var live = SIMD[.bool, 8](fill=False)
        for j in range(8):
            live[j] = (bits >> j) & 1 != 0
        var r = cast_lanes[.uint8](x, live)
        for j in range(8):
            assert_equal(r.below[j], live[j] and x[j] < 0)
            assert_equal(r.above[j], live[j] and x[j] > 255)
            var ok = live[j] and x[j] >= 0 and x[j] <= 255
            assert_equal(r.values[j], UInt8(x[j]) if ok else UInt8(0))


def test_offset_prefixes_and_first_failure() raises:
    var src = List[Int64]()
    for i in range(67):
        src.append(Int64((i * 71) % 256))
    comptime for w in [1, 2, 4, 8, 16]:
        for n in range(66):
            var copy = checked_cast_many[.uint8, w](src[1 : 1 + n])
            assert_equal(len(copy), n)
            for j in range(n):
                assert_equal(copy[j], src[j + 1].try_cast[.uint8]())
            var old = src[n + 1]
            src[n + 1] = -1
            if n > 0:
                assert_equal(copy[n - 1], UInt8(src[n]))
            with assert_raises(
                error=NumericConversionError.negative_overflow(n)
            ):
                _ = checked_cast_many[.uint8, w](src[1:])
            src[n + 1] = old
        var bad: List[Int64] = [0, 12, 1, 7, 256, -1, 700, -2, 0]
        with assert_raises(error=NumericConversionError.positive_overflow(4)):
            _ = checked_cast_many[.uint8, w](bad)
        assert_equal(bad[4], Int64(256))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
