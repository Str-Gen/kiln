"""Bandwidth and profile by direct ordered-adjacency inspection."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    BandwidthProfile,
    graph_bandwidth,
    SimpleUndirectedGraph,
    UndirectedEdge,
    cuthill_mckee,
)
from layout_model import edges, panel, adjacency, permutation


def _check(n: Int, input: List[UndirectedEdge], order: List[Int]) raises:
    var g = SimpleUndirectedGraph(n, input)
    var cells = adjacency(n, input)
    var spans = List[Int](length=n, fill=0)
    var width = 0
    var profile = n
    for i in range(n):
        var u = order[i]
        for j in range(n):
            if cells[u * n + order[j]]:
                spans[u] = max(spans[u], abs(i - j))
        width = max(width, spans[u])
        profile += spans[u]
    var before = order.copy()
    var reverse = order.copy()
    reverse.reverse()
    comptime for w in [1, 2, 4, 8, 16]:
        var shape: BandwidthProfile = graph_bandwidth[w](g, order)
        assert_equal(shape.spans, spans)
        assert_equal(shape.bandwidth, width)
        assert_equal(shape.profile, profile)
        assert_equal(graph_bandwidth[w](g, reverse).spans, spans)
    assert_equal(order, before)


def test_all_small_graphs() raises:
    for n in range(6):
        for mask in range(1 << (n * (n - 1) // 2)):
            _check(n, edges(n, mask), permutation(n, mask))


def test_long_rows_and_tails() raises:
    for n in [7, 8, 9, 16, 17, 32, 33, 66, 129]:
        var input = panel(n)
        var g = SimpleUndirectedGraph(n, input)
        _check(n, input, permutation(n, 771))
        var result = cuthill_mckee(g, [0])
        var shape = graph_bandwidth[8](g, result.order)
        assert_equal(shape.bandwidth, result.bandwidth)
        _check(n, input, result.order)


def test_path_isolates_and_offsets() raises:
    comptime E = UndirectedEdge
    var g = SimpleUndirectedGraph(6, [E(1, 2), E(2, 3), E(3, 4), E(3, 2)])
    var ids: List[Int] = [-1, 0, 1, 2, 3, 4, 5, -1]
    var shape = graph_bandwidth[4](g, ids[1:7])
    var want: List[Int] = [0, 1, 1, 1, 1, 0]
    assert_equal(shape.spans, want)
    assert_equal(shape.bandwidth, 1)
    assert_equal(shape.profile, 10)
    ids[3] = 0
    assert_equal(shape.spans, want)


def test_invalid_order_or_graph() raises:
    var g = SimpleUndirectedGraph(3, [])
    var ids: List[Int] = [0, 1, 2, 2]
    with assert_raises():
        _ = graph_bandwidth(g, ids)
    with assert_raises():
        _ = graph_bandwidth(g, ids[:2])
    for bad in [-1, 0, 1, 3, Int.max]:
        ids[2] = bad
        with assert_raises():
            _ = graph_bandwidth[8](g, ids[:3])
    with assert_raises():
        _ = SimpleUndirectedGraph(3, [UndirectedEdge(1, 1)])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
