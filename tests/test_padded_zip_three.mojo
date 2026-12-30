"""Heterogeneous ragged columns, fill ownership and ordered copies."""

from std.collections import ImmSpan
from std.iter import zip
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import padded_zip_three, StridedView, ViewError


def test_all_shapes() raises:
    var a = List[Int]()
    var b = List[String]()
    var c = List[UInt8]()
    for i in range(10):
        a.append(2 * i)
        b.append(String(i))
        c.append(UInt8(i))
    for n in range(9):
        for m in range(9):
            for k in range(9):
                var u = ImmSpan(a)[1 : 1 + n]
                var v = ImmSpan(b)[2 : 2 + m]
                var w = ImmSpan(c)[:k]
                var rows = padded_zip_three(
                    u, v, w, fills=(-3, String("*"), UInt8(255))
                )
                var count = max(n, max(m, k))
                var x = List[Int]()
                var y = List[String]()
                var z = List[UInt8]()
                for i in range(count):
                    x.append(2 * (i + 1) if i < n else -3)
                    y.append(String(i + 2) if i < m else String("*"))
                    z.append(UInt8(i) if i < k else UInt8(255))
                assert_equal(len(rows), count)
                var it = rows.__iter__()
                var index = 0
                for l, t, r in zip(x, y, z):
                    assert_equal(it.bounds()[0], count - index)
                    var row = next(it)
                    assert_equal(row[0], l)
                    assert_equal(row[1], t)
                    assert_equal(row[2], r)
                    assert_equal(rows[index], row)
                    index += 1
                assert_equal(index, count)
                assert_equal(it.bounds()[1].value(), 0)
                for _ in range(2):
                    with assert_raises():
                        _ = next(it)
                for bad in [Int.min, -1, count, Int.max]:
                    with assert_raises(error=ViewError.index_out_of_bounds):
                        _ = rows[bad]


def test_reverse_and_independent_rows() raises:
    var a: List[Int] = [1, 2, 3, 4, 5, 6]
    var b: List[List[Int]] = [[50]]
    var u = StridedView(ImmSpan(a), 2).reversed()
    var v = StridedView(ImmSpan(b), 1)
    var w = StridedView(ImmSpan(a), 4, start=1)
    var fill: List[Int] = [10]
    var rows = padded_zip_three(u, v, w, fills=(-1, fill^, -3))
    var other = rows.copy()
    var first = rows[0]
    assert_equal(first[0], 5)
    assert_equal(first[2], 2)
    first[1].append(99)
    assert_equal(rows[0][1], [50])
    var last = rows[2]
    assert_equal(last[0], 1)
    assert_equal(last[2], -3)
    last[1].append(22)
    assert_equal(rows[2][1], [10])
    assert_equal(other[1][1], [10])


@fieldwise_init
struct _Seen(Copyable, Movable):
    var id: Int
    var events: ArcPointer[List[Int]]

    def __init__(out self, *, copy: Self):
        self.events = copy.events.copy()
        self.id = copy.id
        self.events[].append(self.id)


def test_ordered_copies() raises:
    var log = ArcPointer(List[Int]())
    var items = List[_Seen]()
    for i in range(4):
        items.append(_Seen(i, log.copy()))
    var a = ImmSpan(items)
    var rows = padded_zip_three(
        a[:1],
        a[1:3],
        a[3:],
        fills=(
            _Seen(4, log.copy()),
            _Seen(5, log.copy()),
            _Seen(6, log.copy()),
        ),
    )
    var it = rows.__iter__()
    assert_equal(len(log[]), 0)
    assert_equal(next(it)[1].id, 1)
    assert_equal(next(it)[1].id, 2)
    assert_equal(log[], [0, 1, 3, 4, 2, 6])
    var owned = rows^.__iter__()
    assert_equal(next(owned)[0].id, 0)
    assert_equal(log[], [0, 1, 3, 4, 2, 6, 0, 1, 3])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
