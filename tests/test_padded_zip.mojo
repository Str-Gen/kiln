"""Zip to the longer logical length, with independent padding on either side."""
from std.collections import ImmSpan
from std.iter import zip
from std.sys import simd_width_of
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import LanePairTransform, padded_zip_lanes
from datastructures import padded_zip, StridedView, ViewError


def test_all_lengths() raises:
    var x = List[Int]()
    var y = List[String]()
    for i in range(34):
        x.append(19 * i)
        y.append(String(i))
    for n in range(34):
        for m in range(34):
            var a = ImmSpan(x)[1 : n + 1]
            var b = ImmSpan(y)[1 : m + 1]
            var pairs = padded_zip(a, b, left_fill=-1, right_fill=String("_"))
            var left = List[Int]()
            var right = List[String]()
            for value in a:
                left.append(value)
            for value in b:
                right.append(value.copy())
            while len(left) < len(right):
                left.append(-1)
            while len(right) < len(left):
                right.append("_")
            assert_equal(len(pairs), len(left))
            var it = pairs.__iter__()
            var i = 0
            for v, w in zip(left, right):
                assert_equal(it.bounds()[0], len(left) - i)
                var row = next(it)
                assert_equal(row[0], v)
                assert_equal(row[1], w)
                assert_equal(pairs[i][0], v)
                assert_equal(pairs[i][1], w)
                i += 1
            for _ in range(2):
                with assert_raises():
                    _ = next(it)
                assert_equal(it.bounds()[1].value(), 0)
            for bad in [-1, len(pairs), Int.max]:
                with assert_raises(error=ViewError.index_out_of_bounds):
                    _ = pairs[bad]
            i = 0
            for v, w in zip(a, b):
                assert_equal(pairs[i][0], v)
                assert_equal(pairs[i][1], w)
                i += 1
            assert_equal(i, min(n, m))


def test_reverse_and_independent_padding() raises:
    var values: List[Int] = [0, 1, 2, 3, 4, 5, 6, 7, 8]
    var src = StridedView(ImmSpan(values), 2, start=1)
    var rhs = StridedView(ImmSpan(values), 4, start=2)
    var p = padded_zip(src.reversed(), rhs, left_fill=11, right_fill=-7)
    var q = p.copy()
    var total = List[Int]()
    for x, y in p:
        total.append(x * 10 + y)
    assert_equal(total, [72, 56, 23, 3])
    assert_equal(q[2][1], -7)
    var empty = List[List[Int]]()
    var pad: List[Int] = [1, 2]
    var z = padded_zip(Span(empty), Span(values), left_fill=pad^, right_fill=-1)
    var row = z[1]
    row[0].append(99)
    assert_equal(z[1][0], [1, 2])


@fieldwise_init
struct _Seen(Copyable, Movable):
    var id: Int
    var events: ArcPointer[List[Int]]

    def __init__(out self, *, copy: Self):
        self.events = copy.events.copy()
        self.id = copy.id
        self.events[].append(self.id)


def test_pull_and_source_copies() raises:
    var seen = ArcPointer(List[Int]())
    var rows = List[_Seen]()
    for i in range(4):
        rows.append(_Seen(i, seen.copy()))
    var a = ImmSpan(rows)
    var z = padded_zip(
        a[:1],
        a[1:],
        left_fill=_Seen(4, seen.copy()),
        right_fill=_Seen(5, seen.copy()),
    )
    assert_equal(len(seen[]), 0)
    var it = z.__iter__()
    assert_equal(len(seen[]), 0)
    var first = next(it)
    assert_equal(first[0].id, 0)
    assert_equal(seen[], [0, 1])
    var second = next(it)
    assert_equal(second[0].id, 4)
    assert_equal(seen[], [0, 1, 4, 2])
    var owned = z^.__iter__()
    assert_equal(next(owned)[0].id, 0)
    assert_equal(seen[], [0, 1, 4, 2, 0, 1])


@fieldwise_init
struct _Mix[d: DType](LanePairTransform):
    comptime Left = Self.d
    comptime Right = DType.int32
    comptime Output = DType.int32

    def apply[
        w: Int
    ](self, a: SIMD[Self.d, w], b: SIMD[.int32, w]) -> SIMD[.int32, w]:
        return a.cast[.int32]() * 3 - b


def _lanes[d: DType, w: Int]() raises:
    var xs = List[Scalar[d]]()
    var ys = List[Int32]()
    for i in range(2 * w + 5):
        xs.append(Scalar[d](i % 97))
        ys.append(Int32(i * 7 - 29))
    for n in [0, 1, w - 1, w, w + 1, 2 * w + 1]:
        for m in [0, 1, w - 1, w, w + 1, 2 * w + 1]:
            for stride in [1, 2, Int.max]:
                var a = StridedView(ImmSpan(xs)[1 : n + 1], stride).reversed()
                var b = StridedView(ImmSpan(ys)[3 : m + 3], 1)
                var z = padded_zip(
                    a, b, left_fill=Scalar[d](17), right_fill=Int32(-13)
                )
                var expected = List[Int32]()
                for x, y in z:
                    expected.append(Int32(x) * 3 - y)
                var it = padded_zip_lanes[w](z, _Mix[d]())
                assert_equal(len(it), len(expected))
                for i in range(min(3, len(expected))):
                    assert_equal(next(it), expected[i])
                var remaining = it.collect()
                assert_equal(len(remaining), max(0, len(expected) - 3))
                for i in range(len(remaining)):
                    assert_equal(remaining[i], expected[i + 3])
                assert_equal(len(it), 0)
                assert_equal(len(it.collect()), 0)
                var bulk = padded_zip_lanes[w](z, _Mix[d]())
                assert_equal(bulk.collect(), expected)


def test_padded_lanes() raises:
    comptime for d in [DType.uint8, DType.int32, DType.float32]:
        _lanes[d, 1]()
        _lanes[d, simd_width_of[d]()]()
    comptime for w in [2, 4, 8, 16, 32, 64]:
        _lanes[DType.uint8, w]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
