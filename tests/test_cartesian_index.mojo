"""Checked bidirectional access without traversing earlier tuples."""

from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    cartesian_pairs,
    cartesian_index,
    cartesian_coordinates,
    StridedView,
    ViewError,
)


def test_all_positions() raises:
    var values = List[Int]()
    for i in range(66):
        values.append(17 * i)
    for m in range(33):
        for n in range(33):
            var a = StridedView(ImmSpan(values)[: 2 * m], 2).reversed()
            var b = StridedView(ImmSpan(values)[1 : 1 + n], 1)
            var grid = cartesian_pairs(a, b)
            var next_pos = 0
            for i in range(m):
                for j in range(n):
                    var k = cartesian_index(grid, i, j)
                    assert_equal(k, next_pos)
                    assert_equal(cartesian_coordinates(grid, k), (i, j))
                    assert_equal(grid[k].first(), a[i])
                    assert_equal(grid[k].second(), b[j])
                    next_pos += 1
            for x in [(-1, 0), (0, -1), (m, 0), (0, n), (Int.max, Int.min)]:
                with assert_raises(error=ViewError.index_out_of_bounds):
                    _ = cartesian_index(grid, x[0], x[1])
            for k in [Int.min, -1, next_pos, Int.max]:
                with assert_raises(error=ViewError.index_out_of_bounds):
                    _ = cartesian_coordinates(grid, k)


def test_access_last_without_materialization() raises:
    var data = List[Int](length=65539, fill=0)
    var span = ImmSpan(data)
    var grid = cartesian_pairs(span, span)
    var k = cartesian_index(grid, 65538, 65538)
    assert_equal(k, 65539 * 65539 - 1)
    assert_equal(cartesian_coordinates(grid, k), (65538, 65538))
    assert_equal(grid[k].first(), 0)


def test_mixed_origins() raises:
    var a = [String("one"), String("two")]
    var b = [0, 0]
    var g = cartesian_pairs(ImmSpan(a), MutSpan(b))
    var pair = g[cartesian_index(g, 1, 0)]
    pair.second() = 7
    assert_equal(pair.first(), String("two"))
    assert_equal(g[cartesian_index(g, 0, 0)].second(), 7)
    assert_equal(b[0], 7)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
