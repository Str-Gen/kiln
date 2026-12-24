"""Ordered fused transforms, true seeds and heterogeneous lane scans."""

from std.collections import ImmSpan
from std.iter import map
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    Monoid,
    IntSum,
    IntMin,
    IntMax,
    LaneTransform,
    LaneMonoid,
    StridedView,
    transform_exclusive_scan,
    transform_inclusive_scan,
    inclusive_scan,
    exclusive_scan,
)


struct _Text(Monoid):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(left: String, right: String) -> String:
        return left + right


def test_scalar_order_and_calls() raises:
    var data: List[Int] = [8, 3, 5, 0]
    var seen = List[Int]()

    def mark(x: Int) {mut seen} -> String:
        seen.append(x)
        return String(x) + "."

    var a = transform_inclusive_scan[_Text](ImmSpan(data), mark, String("x"))
    var expected: List[String] = ["x8.", "x8.3.", "x8.3.5.", "x8.3.5.0."]
    assert_equal(a, expected)
    var it = iter(ImmSpan(data))
    var b = transform_exclusive_scan[_Text](it, mark)
    var prev: List[String] = ["", "8.", "8.3.", "8.3.5."]
    assert_equal(b, prev)
    assert_equal(len(transform_inclusive_scan[_Text](it, mark)), 0)
    assert_equal(
        len(transform_exclusive_scan[_Text](ImmSpan(data)[:0], mark)), 0
    )
    with assert_raises():
        _ = next(it)
    assert_equal(seen, [8, 3, 5, 0, 8, 3, 5, 0])


@fieldwise_init
struct _Scale(Copyable, LaneTransform):
    comptime Input = DType.int8
    comptime Output = DType.int
    var bias: Int

    def apply[w: Int](self, x: SIMD[.int8, w]) -> SIMD[.int, w]:
        return x.cast[.int]() * 2 + self.bias


def _twice(x: Int8) -> Int:
    return Int(x) * 2 + 3


def test_uneven_blocks_and_seeds() raises:
    var data: List[Int8] = [-111]
    for n in range(133):
        var a = ImmSpan(data)[1:]
        var expected = List[Int]()
        for x in map(a, _twice):
            expected.append(x)
        var prefix = inclusive_scan[IntSum](expected, -7)
        var prior = exclusive_scan[IntSum](expected, -7)
        assert_equal(transform_inclusive_scan[IntSum](a, _twice, -7), prefix)
        assert_equal(transform_exclusive_scan[IntSum](a, _twice, -7), prior)
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            assert_equal(
                transform_inclusive_scan[IntSum, w](a, _Scale(3), -7), prefix
            )
            assert_equal(
                transform_exclusive_scan[IntSum, w](a, _Scale(3), -7), prior
            )
        data.append(Int8(n * 41 % 123 - 62))


def test_nonzero_identity_and_reversed_strides() raises:
    var data = List[Int8]()
    for i in range(266):
        data.append(Int8(i % 27 - 8))
    for step in [1, 2, 3, 17, Int.max]:
        var v = StridedView[Int8, _](ImmSpan(data), step, start=1).reversed()
        var a = transform_exclusive_scan[IntMin, 8](v, _Scale(3))
        var b = transform_inclusive_scan[IntMax, 4](v, _Scale(3), -11)
        var it = iter(v)
        assert_equal(transform_exclusive_scan[IntMin](it, _twice), a)
        var lo = Int.max
        var hi = -11
        for i in range(len(v)):
            assert_equal(a[i], lo)
            lo = min(lo, _twice(v[i]))
            hi = max(hi, _twice(v[i]))
            assert_equal(b[i], hi)


struct _Last(LaneMonoid):
    # Rightmost value other than 255. Associative, noncommutative.
    comptime dtype = DType.uint8
    comptime Value = UInt8

    @staticmethod
    def identity() -> UInt8:
        return 255

    @staticmethod
    def combine(left: UInt8, right: UInt8) -> UInt8:
        return left if right == 255 else right

    @staticmethod
    def combine_lanes[
        w: Int
    ](left: SIMD[.uint8, w], right: SIMD[.uint8, w]) -> SIMD[.uint8, w]:
        return right.eq(255).select(left, right)


@fieldwise_init
struct _Tag(Copyable, LaneTransform):
    comptime Input = DType.uint8
    comptime Output = DType.uint8

    def apply[w: Int](self, x: SIMD[.uint8, w]) -> SIMD[.uint8, w]:
        return (x & 3).eq(1).select(x, SIMD[.uint8, w](255))


def test_noncommutative_simd() raises:
    var values = List[UInt8]()
    for i in range(255):
        values.append(UInt8(i))
    var data = ImmSpan(values)
    var expected = List[UInt8]()
    for x in data:
        expected.append(x if x % 4 == 1 else 255)
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        assert_equal(
            transform_exclusive_scan[_Last, w](data, _Tag(), 93),
            exclusive_scan[_Last](expected, 93),
        )
        assert_equal(
            transform_inclusive_scan[_Last, w](data, _Tag()),
            inclusive_scan[_Last](expected),
        )


@fieldwise_init
struct _Identity(Copyable, LaneTransform):
    comptime Input = DType.int
    comptime Output = DType.int

    def apply[w: Int](self, x: SIMD[.int, w]) -> SIMD[.int, w]:
        return x


def test_block_sum_beyond_signed_range() raises:
    var a: List[Int] = [Int.max, 1, -2, 1, Int.min, Int.max, 0]
    var data = ImmSpan(a)
    for initial in [-4, -1]:
        assert_equal(
            transform_inclusive_scan[IntSum, 4](data, _Identity(), initial),
            inclusive_scan[IntSum](data, initial),
        )
        assert_equal(
            transform_exclusive_scan[IntSum, 2](data, _Identity(), initial),
            exclusive_scan[IntSum](data, initial),
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
