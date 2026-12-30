"""Pair order, strided address identity, move-only borrows and overflow."""
from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    cartesian_pairs,
    cartesian_size,
    StridedView,
    ViewError,
)


def test_nested_loop_oracle() raises:
    var a = List[String]()
    var b = List[Int]()
    for i in range(34):
        a.append(String(i))
        b.append(3 * i)
    for m in range(33):
        for n in range(33):
            var x = ImmSpan(a)[1 : m + 1]
            var y = ImmSpan(b)[2 : n + 2]
            var rows = cartesian_pairs(x, y)
            assert_equal(len(rows), m * n)
            var cursor = rows.__iter__()
            var count = 0
            for i in range(m):
                for j in range(n):
                    var bounds = cursor.bounds()
                    assert_equal(bounds[0], m * n - count)
                    assert_equal(bounds[1].value(), m * n - count)
                    var pair = next(cursor)
                    assert_true(Pointer(to=pair.first()) == Pointer(to=x[i]))
                    assert_true(Pointer(to=pair.second()) == Pointer(to=y[j]))
                    assert_equal(rows[count].first(), x[i])
                    assert_equal(rows[count].second(), y[j])
                    count += 1
            assert_equal(cursor.bounds()[0], 0)
            with assert_raises():
                _ = next(cursor)
            for k in [-1, len(rows), Int.max]:
                with assert_raises(error=ViewError.index_out_of_bounds):
                    _ = rows[k]


@fieldwise_init
struct Cell(Movable):
    var id: Int


def test_mutable_occurrences() raises:
    var a = [Cell(0), Cell(0)]
    var b = [Cell(0), Cell(0), Cell(0)]
    var view = cartesian_pairs(MutSpan(a), MutSpan(b))
    var alias = view.copy()
    for pair in view:
        pair.first().id += 1
        pair.second().id += 1
    assert_equal(alias[2].first().id, 3)
    assert_equal(alias[3].second().id, 2)
    var saved = alias[1]
    saved.first().id = 12
    saved.second().id = 13
    assert_equal(view[0].first().id, 12)
    assert_equal(view[4].second().id, 13)
    assert_equal(a[0].id, 12)
    assert_equal(b[1].id, 13)


def test_reverse_and_shared_input() raises:
    var ids = [0, 1, 2, 3, 4, 5, 6, 7, 8]
    var x = StridedView(ImmSpan(ids), 2).reversed()
    var y = StridedView(ImmSpan(ids), 3, start=1)
    var k = 0
    for p in cartesian_pairs(x, y):
        assert_equal(p.first(), 8 - 2 * (k // 3))
        assert_equal(p.second(), 1 + 3 * (k % 3))
        k += 1
    assert_equal(k, 15)


def test_product_boundaries() raises:
    assert_equal(cartesian_size(0, Int.max), 0)
    assert_equal(cartesian_size(Int.max, 1), Int.max)
    assert_equal(cartesian_size(Int.max // 2, 2), Int.max - 1)
    for values in [
        (Int.min, 0),
        (0, -1),
        (Int.max // 2 + 1, 2),
        (Int.max, Int.max),
    ]:
        with assert_raises(error=ViewError.size_overflow):
            _ = cartesian_size(values[0], values[1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
