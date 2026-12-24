"""Lazy ownership, heterogeneous results, captures and SIMD draining."""

from std.collections import ImmSpan
from std.iter import map
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    transformed,
    filtered,
    LaneTransform,
    transform_lanes,
    StridedView,
    IntSum,
    Monoid,
    inclusive_scan,
    exclusive_scan,
)
from lifetime_probe import LifetimeProbe


def test_source_and_closure_counts() raises:
    var items: List[Int] = [3, 4, 6, 8, 1, 0]
    var calls = List[Int]()
    var scale = 17

    def convert(var x: Int) {scale, mut calls} -> Float64:
        calls.append(x)
        return Float64(x * scale) * 0.5

    var it = transformed(items, convert^)
    assert_equal(it.bounds()[0], len(items))
    assert_equal(next(it), 25.5)
    assert_equal(it.bounds()[1].value(), 5)
    assert_equal(next(it), 34.0)
    var expected: List[Int] = [3, 4]
    assert_equal(calls, expected)
    items[0] = 100
    assert_equal(items[2], 6)


@fieldwise_init
struct _Record(Copyable, Movable):
    var id: Int
    var copies: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.id = copy.id
        self.copies = copy.copies
        self.copies[] += 1


def test_list_moves_and_borrowed_copies() raises:
    var copies = ArcPointer[Int](0)
    var a = List[_Record]()
    for i in range(19):
        a.append(_Record(i, copies))

    def id(var x: _Record) -> Int:
        return x.id

    var one = transformed(a, id)
    assert_equal(copies[], 0)
    assert_equal(next(one), 0)
    assert_equal(copies[], 1)
    var two = filtered(a, lambda x: x.id == 2)
    assert_equal(copies[], 1)
    assert_equal(next(two).id, 2)
    assert_equal(copies[], 4)
    var moved = filtered(a^, lambda x: x.id >= 5)
    var indices = transformed(moved^, id)
    assert_equal(next(indices), 5)
    assert_equal(next(indices), 6)
    assert_equal(copies[], 4)


def test_stdlib_map_and_stream_scan() raises:
    var items = List[Int]()
    for n in range(67):
        var bias = n * 3

        def affine(var x: Int) {bias} -> Int:
            return bias - 2 * x

        var expected = List[Int]()
        for x in map(items, affine):
            expected.append(x)
        var a = transformed(items, affine)
        var b = transformed(items, affine)
        assert_equal(
            inclusive_scan[IntSum](a, 12),
            inclusive_scan[IntSum, 4](ImmSpan(expected), 12),
        )
        assert_equal(
            exclusive_scan[IntSum](b),
            exclusive_scan[IntSum, 8](ImmSpan(expected)),
        )
        for _ in range(2):
            with assert_raises():
                _ = next(a)
            assert_equal(a.bounds()[0], 0)
            assert_equal(a.bounds()[1].value(), 0)
        items.append(13 * n % 23 - 11)


struct Join(Monoid):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(a: String, b: String) -> String:
        return a + b


def test_filter_both_orders_and_noncommutative_scan() raises:
    var x: List[Int] = [3, 6, 1, 0, 7, 9]
    var a = filtered(x, lambda v: v % 2 == 1)
    var words = transformed(a^, lambda (v: Int) -> String: String(v))
    var expected: List[String] = ["A3", "A31", "A317", "A3179"]
    assert_equal(inclusive_scan[Join](words, "A"), expected)
    var b = transformed(x, lambda (v: Int) -> Int: v * v)
    var keep = filtered(b^, lambda y: y < 40)
    var before: List[Int] = [0, 9, 45, 46]
    assert_equal(exclusive_scan[IntSum](keep), before)


def _own(counts: ArcPointer[List[Int]]) raises:
    var moves = ArcPointer[Int](0)
    var values: List[Int] = [0, 1, 2, 3, 4]

    def make(var x: Int) {counts, moves} -> LifetimeProbe:
        return LifetimeProbe(x, counts, moves)

    def back(var v: LifetimeProbe) -> Int:
        return 2 * v.id + 1

    var objects = transformed(values^, make)
    var kept = filtered(objects^, lambda v: v.id > 0)
    var numbers = transformed(kept^, back)
    assert_equal(next(numbers), 3)
    assert_equal(next(numbers), 5)


def test_move_only_results_and_inputs() raises:
    var counts = ArcPointer[List[Int]](List[Int](length=5, fill=0))
    _own(counts)
    var expected: List[Int] = [1, 1, 1, 0, 0]
    assert_equal(counts[], expected)


@fieldwise_init
struct _Convert(LaneTransform):
    comptime Input = DType.uint8
    comptime Output = DType.float64
    var bias: Float64

    def apply[w: Int](self, x: SIMD[.uint8, w]) -> SIMD[.float64, w]:
        return x.cast[.float64]() * 2 + self.bias


def test_lane_draining_after_partial_consumption() raises:
    var values: List[UInt8] = [99]
    for n in range(68):
        var a = ImmSpan(values)[1:]
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            for skip in [0, 1, 2, 3, 7, 15, 16, 17, n]:
                var it = transform_lanes[w](a, _Convert(0.25))
                assert_equal(len(it), n)
                for i in range(min(skip, n)):
                    assert_equal(next(it), Float64(a[i]) * 2 + 0.25)
                assert_equal(it.bounds()[0], n - min(skip, n))
                var tail = it.collect()
                assert_equal(len(tail), n - min(skip, n))
                for i in range(len(tail)):
                    assert_equal(tail[i], Float64(a[skip + i]) * 2 + 0.25)
                assert_equal(len(it.collect()), 0)
                with assert_raises():
                    _ = next(it)
        values.append(UInt8(n * 7 % 256))


def test_lane_source_and_scan_fusion() raises:
    var values = List[UInt8]()
    for i in range(251):
        values.append(UInt8(i))
    for step in [1, 2, 5, 16, 31, Int.max]:
        var v = StridedView[UInt8, _](ImmSpan(values), step, start=1)
        var it = transform_lanes[8](v, _Convert(1))
        var projected = transformed(it^, lambda (x: Float64) -> Int: Int(x))
        var got = inclusive_scan[IntSum](projected, 7)
        var total = 7
        assert_equal(len(got), len(v))
        for i in range(len(v)):
            total += 2 * Int(v[i]) + 1
            assert_equal(got[i], total)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
