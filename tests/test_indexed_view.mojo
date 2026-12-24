"""Borrowed labels, physical reversal and logical stride composition."""

from std.collections import ImmSpan, MutSpan
from std.iter import enumerate
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    StridedView,
    ViewError,
    indexed_view,
    indexed_lanes,
    LanePairTransform,
    pack_strided,
    zip_view,
    LaneTransform,
    transform_lanes,
)


def test_reverse_and_label() raises:
    var storage: List[Int] = [-111]
    for n in range(72):
        var src = ImmSpan(storage)[1:]
        var expected = List[Int]()
        for x in reversed(src):
            expected.append(x)
        var a = StridedView[Int, _](src, 1)
        var b = a.reversed()
        assert_equal(b.step(), -1)
        var it = reversed(a)
        var indexed = indexed_view(b, start=-7)
        var numbered = iter(indexed)
        for label, item in enumerate(expected, start=-7):
            assert_equal(next(it), item)
            var cell = next(numbered)
            assert_equal(cell.index, label)
            assert_equal(cell.value(), item)
            assert_equal(indexed[label + 7].value(), item)
        for _ in range(2):
            assert_equal(numbered.bounds()[0], 0)
            with assert_raises():
                _ = next(numbered)
        assert_equal(pack_strided[8](b.reversed()), storage[1:])
        storage.append(97 * n - 6)


def test_nested_reversals_and_steps() raises:
    var data: List[UInt8] = [255]
    for n in range(133):
        for step in [1, 2, 3, 5, 65]:
            var a = StridedView[UInt8, _](ImmSpan(data)[1:], step).reversed()
            var end = len(a)
            for start in [0, end // 2, end]:
                for k in [1, 2, 3]:
                    var b = a.every(k, start=start)
                    assert_equal(b.step(), -step * k)
                    var expected = List[UInt8]()
                    for i in range(start, end, k):
                        var x = (end - 1 - i) * step
                        assert_equal(b.offset(len(expected)), x)
                        expected.append(data[1 + x])
                    comptime for w in [1, 2, 4, 8, 16]:
                        assert_equal(pack_strided[w](b), expected)
                    var paired = zip_view(b, b.reversed())
                    for i in range(len(expected)):
                        assert_equal(paired.left(i), expected[i])
                        assert_equal(
                            paired.right(i), expected[len(expected) - 1 - i]
                        )
        data.append(UInt8(n))


@fieldwise_init
struct _Record(Movable):
    var field: Int


def test_move_only_mutation() raises:
    var data = List[_Record]()
    for i in range(9):
        data.append(_Record(i))
    var v = StridedView[_Record, _](MutSpan(data), 2).reversed()
    var labels = indexed_view(v, start=10)
    var i = 0
    for cell in labels:
        assert_equal(cell.index, i + 10)
        cell.value().field = 10 * cell.index
        i += 1
    assert_equal(i, 5)
    labels[3].value().field += 1
    v.reversed()[2].field += 2
    for j in range(len(data)):
        var expected = (
            j if j % 2 else 140 - 5 * j + Int(j == 2) + 2 * Int(j == 4)
        )
        assert_equal(data[j].field, expected)
    var direct = indexed_view(MutSpan(data))
    direct[1].value().field = 0
    assert_equal(data[1].field, 0)


def test_label_and_step_limits() raises:
    var items: List[Int] = [4, 8, 3]
    var data = ImmSpan(items)
    var labels = indexed_view(data, start=Int.max - 2)
    assert_equal(labels[2].index, Int.max)
    var it = iter(labels)
    for i in range(3):
        assert_equal(next(it).index, Int.max - 2 + i)
    with assert_raises():
        _ = next(it)
    assert_equal(indexed_view(data, start=Int.min)[0].index, Int.min)
    var overflow = False
    try:
        _ = indexed_view(data, start=Int.max - 1)
    except err:
        assert_equal(err, ViewError.index_overflow)
        overflow = True
    assert_true(overflow)
    for start in [1, 3]:
        var v = StridedView[Int, _](data, Int.max, start=start).reversed()
        assert_equal(v.step(), -Int.max)
        assert_equal(v.reversed().step(), Int.max)
        var a = indexed_view(v, start=Int.max)
        assert_equal(len(a), Int(start == 1))
        if start == 1:
            assert_equal(a[0].value(), 8)
            assert_equal(a[0].index, Int.max)
        with assert_raises():
            _ = v.every(2)
        with assert_raises():
            _ = v.every(1, start=len(v) + 1)
        for i in [Int.min, -1, len(a), Int.max]:
            with assert_raises():
                _ = a[i]


@fieldwise_init
struct _Widen(Copyable, LaneTransform):
    comptime Input = DType.int8
    comptime Output = DType.int32

    def apply[w: Int](self, x: SIMD[.int8, w]) -> SIMD[.int32, w]:
        return x.cast[.int32]() * 2


def test_reversed_wide_loads() raises:
    var items = List[Int8]()
    for i in range(262):
        items.append(Int8(i % 120))
    for k in [1, 2, 3]:
        var v = StridedView[Int8, _](ImmSpan(items), k, start=1).reversed()
        var it = transform_lanes[64](v, _Widen())
        var out_values = it.collect()
        for i in range(len(v)):
            assert_equal(out_values[i], Int32(v[i]) * 2)


@fieldwise_init
struct _Mix(Copyable, LanePairTransform):
    comptime Left = DType.int
    comptime Right = DType.uint8
    comptime Output = DType.uint32

    def apply[
        w: Int
    ](self, i: SIMD[.int, w], x: SIMD[.uint8, w]) -> SIMD[.uint32, w]:
        return i.cast[.uint32]() ^ x.cast[.uint32]()


def test_indexed_lanes() raises:
    var storage: List[UInt8] = [255]
    for n in range(133):
        for step in [1, 2, 3]:
            var v = StridedView[UInt8, _](ImmSpan(storage)[1:], step).reversed()
            var size = len(v)
            for base in [Int.min, -3, Int.max - max(size - 1, 0)]:
                var labels = indexed_view(v, start=base)
                var expected = List[UInt32]()
                for i in range(size):
                    expected.append(UInt32(base + i) ^ UInt32(v[i]))
                comptime for w in [1, 2, 4, 8, 16, 32, 64]:
                    var it = indexed_lanes[w](labels, _Mix())
                    var k = min(size, 3)
                    for i in range(k):
                        assert_equal(next(it), expected[i])
                    assert_equal(it.collect(), expected[k:])
        storage.append(UInt8(n))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
