"""Automatic starts against all-pairs distances and ordered BFS layers."""
from std.testing import TestSuite, assert_equal
from datastructures import (
    SimpleUndirectedGraph,
    UndirectedEdge,
    pseudo_peripheral_starts,
    auto_cuthill_mckee,
    cuthill_mckee,
)
from layout_model import edges, panel, adjacency


def _model(n: Int, input: List[UndirectedEdge]) -> List[Int]:
    var cells = adjacency(n, input)
    var d = List[Int](length=n * n, fill=n + 1)
    var degree = List[Int](length=n, fill=0)
    for u in range(n):
        d[u * n + u] = 0
        for v in range(n):
            if cells[u * n + v]:
                d[u * n + v] = 1
                degree[u] += 1
    for k in range(n):
        for u in range(n):
            for v in range(n):
                d[u * n + v] = min(d[u * n + v], d[u * n + k] + d[k * n + v])
    var want = List[Int]()
    for root in range(n):
        var first = True
        for j in range(root):
            first &= d[root * n + j] > n
        if not first:
            continue
        var here = root
        var previous = -1
        while True:
            var ecc = 0
            for v in range(n):
                var distance = d[here * n + v]
                if distance <= n:
                    ecc = max(ecc, distance)
            if ecc <= previous:
                break
            previous = ecc
            # Reconstruct a distance shell at a time by rereading
            # input in its original order, independent of stored rows.
            var shell: List[Int] = [here]
            for level in range(1, ecc + 1):
                var layer = List[Int]()
                var assigned = List[Bool](length=n, fill=False)
                for u in shell:
                    for e in input:
                        if e.u != u and e.v != u:
                            continue
                        var v = e.v if e.u == u else e.u
                        if d[here * n + v] == level and not assigned[v]:
                            layer.append(v)
                            assigned[v] = True
                shell = layer^
            here = shell[0]
            for v in shell:
                if degree[v] < degree[here]:
                    here = v
        want.append(here)
    return want^


def _check(n: Int, input: List[UndirectedEdge]) raises:
    var g = SimpleUndirectedGraph(n, input)
    var expected = _model(n, input)
    comptime for w in [1, 2, 4, 8, 16]:
        assert_equal(pseudo_peripheral_starts[w](g), expected)
        for reverse in [False, True]:
            var a = auto_cuthill_mckee[w](g, reverse=reverse)
            var b = cuthill_mckee(g, expected, reverse=reverse)
            assert_equal(a.order, b.order)
            assert_equal(a.inverse, b.inverse)
            assert_equal(a.bandwidth, b.bandwidth)
            assert_equal(a.original_bandwidth, b.original_bandwidth)


def test_all_small_components() raises:
    for n in range(6):
        for mask in range(1 << (n * (n - 1) // 2)):
            _check(n, edges(n, mask))


def test_ties_and_reversal() raises:
    comptime E = UndirectedEdge
    var e: List[E] = [E(0, 4), E(0, 2), E(3, 0), E(2, 0), E(6, 5)]
    var g = SimpleUndirectedGraph(7, e)
    var want: List[Int] = [2, 1, 6]
    assert_equal(pseudo_peripheral_starts(g), want)
    assert_equal(
        auto_cuthill_mckee(g).order, cuthill_mckee(g, want, reverse=True).order
    )
    _check(7, e)
    e.reverse()
    _check(7, e)


def test_vector_discovery_and_isolates() raises:
    for n in [8, 9, 16, 17, 32, 33, 65]:
        _check(n + 2, panel(n))
    var empty = SimpleUndirectedGraph(4099, [])
    var starts = pseudo_peripheral_starts[16](empty)
    assert_equal(len(starts), 4099)
    for v in range(4099):
        assert_equal(starts[v], v)


def test_improvement_across_several_layers() raises:
    # Vertices 0, 12, 14, 6, 9 have eccentricities 4, 5, 6, 7, 7.
    # An early stop after the first sweep would choose the wrong seed.
    comptime E = UndirectedEdge
    var e: List[E] = [
        E(1, 0),
        E(2, 1),
        E(3, 2),
        E(4, 3),
        E(5, 3),
        E(6, 5),
        E(7, 1),
        E(8, 7),
        E(9, 8),
        E(10, 1),
        E(11, 2),
        E(12, 11),
        E(13, 7),
        E(14, 10),
        E(3, 0),
        E(11, 13),
        E(7, 10),
    ]
    var g = SimpleUndirectedGraph(15, e)
    var want: List[Int] = [9]
    assert_equal(pseudo_peripheral_starts(g), want)
    _check(15, e)


def test_long_path_no_recursion() raises:
    var n = 16385
    var input = List[UndirectedEdge]()
    for i in range(1, n):
        input.append(UndirectedEdge(i, i - 1))
    var g = SimpleUndirectedGraph(n, input)
    var shape = auto_cuthill_mckee[8](g)
    assert_equal(shape.bandwidth, 1)
    assert_equal(shape.original_bandwidth, 1)
    for i in range(n):
        assert_equal(shape.order[i], i)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
