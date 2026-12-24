"""Check the active rows induced by every ordered prefix."""
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import abs, sqrt
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    Wavefront,
    graph_wavefront,
    smallest_last_order,
)
from layout_model import edges, panel, permutation, adjacency


def _check(n: Int, input: List[UndirectedEdge], order: List[Int]) raises:
    var g = SimpleUndirectedGraph(n, input)
    var cells = adjacency(n, input)
    var want = List[Int]()
    var peak = 0
    var total = 0
    var squares = 0
    for p in range(n):
        var count = 1
        for j in range(p + 1, n):
            for i in range(p + 1):
                if cells[order[i] * n + order[j]]:
                    count += 1
                    break
        peak = max(peak, count)
        total += count
        squares += count * count
        want.append(count)
    var before = order.copy()
    comptime for w in [1, 2, 4, 8, 16]:
        var result: Wavefront = graph_wavefront[w](g, order)
        assert_equal(result.counts, want)
        assert_equal(result.peak, peak)
        assert_equal(result.mean, Float64(total) / Float64(max(n, 1)))
        assert_true(
            abs(result.rms - sqrt(Float64(squares) / Float64(max(n, 1))))
            < 1e-12
        )
    assert_equal(order, before)


def test_all_small_prefixes() raises:
    for n in range(6):
        for mask in range(1 << (n * (n - 1) // 2)):
            _check(n, edges(n, mask), permutation(n, mask))


def test_wide_rows_and_components() raises:
    for n in [15, 16, 17, 31, 32, 33, 82, 129]:
        var input = panel(n)
        var g = SimpleUndirectedGraph(n + 3, input)
        _check(n + 3, input, permutation(n + 3, 17))
        _check(n + 3, input, smallest_last_order(g).order)


def test_star_orientation_and_isolates() raises:
    comptime E = UndirectedEdge
    var edges_in: List[E] = [E(0, 1), E(3, 0), E(0, 4), E(1, 0), E(0, 2)]
    var g = SimpleUndirectedGraph(6, edges_in)
    var ids: List[Int] = [-1, 0, 1, 2, 3, 4, 5, -1]
    var start = graph_wavefront[4](g, ids[1:7])
    var want: List[Int] = [5, 4, 3, 2, 1, 1]
    assert_equal(start.counts, want)
    ids.reverse()
    var end = graph_wavefront[4](g, ids[1:7])
    var reversed: List[Int] = [1, 2, 2, 2, 2, 1]
    assert_equal(end.counts, reversed)
    assert_equal(start.peak, 5)
    assert_equal(end.peak, 2)
    _check(67, [], permutation(67, 123))


def test_invalid_orders() raises:
    var g = SimpleUndirectedGraph(3, [])
    var ids: List[Int] = [0, 1, 2, 3]
    with assert_raises():
        _ = graph_wavefront(g, ids)
    with assert_raises():
        _ = graph_wavefront(g, ids[:0])
    for bad in [1, 2, 3, -1, Int.max]:
        ids[0] = bad
        with assert_raises():
            _ = graph_wavefront[16](g, ids[:3])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
