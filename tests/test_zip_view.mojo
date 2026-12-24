"""Shortest-prefix pairing, borrowed aliases and pure lane combination."""
from std.collections import ImmSpan, MutSpan
from std.iter import zip
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    zip_view,
    ZipPolicy,
    ViewError,
    zip_lanes,
    LanePairTransform,
    StridedView,
    transformed,
    inclusive_scan,
    IntSum,
)


def test_native_zip_on_unequal_inputs() raises:
    var xs = List[Int]()
    var ys = List[String]()
    for i in range(20):
        xs.append(i * 19)
        ys.append(String(i))
    for n in range(20):
        for m in range(20):
            var a = ImmSpan(xs)[:n]
            var b = ImmSpan(ys)[1 : m + 1]
            var pairs = zip_view(a, b)
            assert_equal(len(pairs), min(n, m))
            var it = pairs.__iter__()
            var i = 0
            for row in zip(a, b):
                assert_equal(it.bounds()[0], min(n, m) - i)
                var v = next(it)
                assert_equal(row[0], v[0])
                assert_equal(row[1], v[1])
                assert_equal(pairs[i][0], row[0])
                assert_equal(pairs.left(i), a[i])
                assert_equal(pairs.right(i), b[i])
                i += 1
            assert_equal(i, len(pairs))
            for _ in range(2):
                with assert_raises():
                    _ = next(it)
                assert_equal(it.bounds()[1].value(), 0)
            for k in [-1, min(n, m), Int.max]:
                with assert_raises():
                    _ = pairs[k]
                with assert_raises():
                    _ = pairs.left(k)
                with assert_raises():
                    _ = pairs.right(k)
            if n == m:
                assert_equal(len(zip_view(a, b, policy=ZipPolicy.equal)), n)
            else:
                with assert_raises(error=ViewError.length_mismatch):
                    _ = zip_view(a, b, policy=ZipPolicy.equal)


@fieldwise_init
struct _Probe(Copyable, Movable):
    var id: Int
    var copies: ArcPointer[List[Int]]

    def __init__(out self, *, copy: Self):
        self.id = copy.id
        self.copies = copy.copies
        self.copies[][self.id] += 1


def test_no_overshoot_or_hidden_copy() raises:
    var copies = ArcPointer[List[Int]](List[Int](length=7, fill=0))
    var data = List[_Probe]()
    for j in range(7):
        data.append(_Probe(j, copies))
    var x = ImmSpan(data)[:5]
    var y = ImmSpan(data)[5:]
    with assert_raises(error=ViewError.length_mismatch):
        _ = zip_view(x, y, policy=ZipPolicy.equal)
    var z = zip_view(x, y)
    assert_equal(z.left(1).id, 1)
    assert_equal(z.right(1).id, 6)
    for n in copies[]:
        assert_equal(n, 0)
    var it = z.__iter__()
    var a = next(it)
    assert_equal(a[0].id, 0)
    var expected: List[Int] = [1, 0, 0, 0, 0, 1, 0]
    assert_equal(copies[], expected)
    var b = next(it)
    assert_equal(b[1].id, 6)
    for _ in range(2):
        with assert_raises():
            _ = next(it)
    expected[1] = 1
    expected[6] = 1
    assert_equal(copies[], expected)


@fieldwise_init
struct _Owned(Movable):
    var id: Int


def test_mutation_and_aliasing() raises:
    var a = List[_Owned]()
    var b: List[Int] = [10, 11, 12, 13]
    for j in range(3):
        a.append(_Owned(j))
    var pairs = zip_view(MutSpan(a), MutSpan(b))
    pairs.left(1).id += 20
    pairs.right(2) = 900
    assert_equal(a[1].id, 21)
    assert_equal(b[2], 900)
    var same = ImmSpan(b)
    var alias = zip_view(same, same[1:])
    assert_equal(alias.right(0), alias.left(1))
    var shifted = transformed(
        alias, lambda (p: Tuple[Int, Int]) -> Int: p[1] - p[0]
    )
    var want: List[Int] = [11, 900, 13]
    assert_equal(inclusive_scan[IntSum](shifted, b[0]), want)


@fieldwise_init
struct _Mix(LanePairTransform):
    comptime Left = DType.uint8
    comptime Right = DType.int32
    comptime Output = DType.int
    var k: Int

    def apply[
        w: Int
    ](self, a: SIMD[.uint8, w], b: SIMD[.int32, w]) -> SIMD[.int, w]:
        return a.cast[.int]() * self.k + b.cast[.int]()


def test_lane_transform_distinct_types_steps_and_partial_output() raises:
    var xs = List[UInt8]()
    var ys = List[Int32]()
    for i in range(520):
        xs.append(UInt8(i % 191))
        ys.append(Int32(17 * i - 95))
    for left in [1, 2, 3, 7, Int.max]:
        for right in [1, 2, 5, 11, Int.max]:
            var a = StridedView[UInt8, _](ImmSpan(xs), left, start=1)
            var b = StridedView[Int32, _](ImmSpan(ys), right, start=3)
            var z = zip_view(a, b)
            var expected = List[Int]()
            for i in range(min(len(a), len(b))):
                expected.append(3 * Int(a[i]) + Int(b[i]))
            comptime for w in [1, 2, 4, 8, 16, 32, 64]:
                var it = zip_lanes[w](z, _Mix(3))
                assert_equal(len(it), len(expected))
                for i in range(min(len(expected), 3)):
                    assert_equal(next(it), expected[i])
                var rest = it.collect()
                assert_equal(len(rest), max(0, len(expected) - 3))
                for i in range(len(rest)):
                    assert_equal(rest[i], expected[i + 3])
                assert_equal(len(it), 0)
                with assert_raises():
                    _ = next(it)
    var empty = zip_view(ImmSpan(xs)[:0], ImmSpan(ys))
    var unused = zip_lanes[8](empty, _Mix(1))
    assert_equal(len(unused.collect()), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
