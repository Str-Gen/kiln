"""Exhaustive mixed-radix checks and independent mutable borrows."""
from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    cartesian_triples,
    cartesian_size,
    cartesian_index,
    cartesian_coordinates,
    StridedView,
    ViewError,
)


def test_all_shapes() raises:
    var a = List[String]()
    var b = List[Int]()
    var c = List[UInt8]()
    for i in range(13):
        a.append(String(i))
        b.append(3 * i)
        c.append(UInt8(i + 2))
    for m in range(11):
        for n in range(11):
            for p in range(11):
                var x = ImmSpan(a)[:m]
                var y = ImmSpan(b)[1 : n + 1]
                var z = ImmSpan(c)[2 : p + 2]
                var grid = cartesian_triples(x, y, z)
                assert_equal(len(grid), m * n * p)
                var it = grid.__iter__()
                var k = 0
                for i in range(m):
                    for j in range(n):
                        for h in range(p):
                            assert_equal(it.bounds()[0], m * n * p - k)
                            var row = next(it)
                            assert_equal(cartesian_index(grid, i, j, h), k)
                            assert_equal(
                                cartesian_coordinates(grid, k), (i, j, h)
                            )
                            assert_true(
                                Pointer(to=row.first()) == Pointer(to=x[i])
                            )
                            assert_true(
                                Pointer(to=grid[k].second()) == Pointer(to=y[j])
                            )
                            assert_true(
                                Pointer(to=row.third()) == Pointer(to=z[h])
                            )
                            k += 1
                assert_equal(it.bounds()[0], 0)
                for bad in [
                    (m, 0, 0),
                    (0, n, 0),
                    (0, 0, p),
                    (-1, 0, 0),
                    (0, -1, 0),
                    (0, 0, -1),
                ]:
                    with assert_raises(error=ViewError.index_out_of_bounds):
                        _ = cartesian_index(grid, bad[0], bad[1], bad[2])
                with assert_raises(error=ViewError.index_out_of_bounds):
                    _ = cartesian_coordinates(grid, k)
                with assert_raises(error=ViewError.index_out_of_bounds):
                    _ = grid[-1]


@fieldwise_init
struct Cell(Movable):
    var id: Int


def test_strides_and_writes() raises:
    var a = [Cell(0), Cell(0), Cell(0)]
    var b = [1, 2, 3, 4, 5]
    var c = [Cell(0), Cell(0)]
    var left = StridedView(MutSpan(a), 2).reversed()
    var middle = StridedView(ImmSpan(b), 2, start=1)
    var right = StridedView(MutSpan(c), 1)
    var grid = cartesian_triples(left, middle, right)
    for row in grid:
        row.first().id += row.second()
        row.third().id += 1
    grid[1].first().id += 1
    assert_equal(a[0].id, 12)
    assert_equal(a[1].id, 0)
    assert_equal(a[2].id, 13)
    for i in range(2):
        assert_equal(c[i].id, 4)


def test_empty_precedes_overflow() raises:
    for s in [(0, Int.max, 2), (Int.max, 0, 2), (Int.max, 2, 0)]:
        assert_equal(cartesian_size(s[0], s[1], s[2]), 0)
    assert_equal(cartesian_size(1, 1, Int.max), Int.max)
    for bad in [
        (0, 0, -1),
        (Int.min, 0, 0),
        (Int.max, 2, 1),
        (2, 2, Int.max // 4 + 1),
    ]:
        with assert_raises(error=ViewError.size_overflow):
            _ = cartesian_size(bad[0], bad[1], bad[2])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
