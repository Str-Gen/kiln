"""Verify component cuts and representatives with independent queue walks."""

from std.collections.deque import Deque
from std.testing import TestSuite, assert_equal, assert_raises, assert_true

from datastructures import UndirectedEdge, connecting_edges


def _groups(
    n: Int, edges: List[UndirectedEdge]
) raises -> List[Tuple[Int, Int]]:
    var groups = List[Tuple[Int, Int]]()
    var seen = List[Bool](length=n, fill=False)
    for start in range(n):
        if seen[start]:
            continue
        var pending = Deque[Int]()
        pending.append(start)
        seen[start] = True
        var last = start
        while len(pending):
            var u = pending.popleft()
            last = max(last, u)
            for edge in edges:
                if edge.u != u and edge.v != u:
                    continue
                var v = edge.v if edge.u == u else edge.u
                if not seen[v]:
                    seen[v] = True
                    pending.append(v)
        groups.append((start, last))
    return groups^


def _check(n: Int, var edges: List[UndirectedEdge]) raises:
    var groups = _groups(n, edges)
    var added = connecting_edges(n, edges)
    assert_equal(len(added), max(0, len(groups) - 1))
    for i in range(len(added)):
        assert_equal(added[i].u, groups[i][1])
        assert_equal(added[i].v, groups[i + 1][0])
        edges.append(added[i].copy())
        assert_equal(len(_groups(n, edges)), len(groups) - i - 1)
    assert_true(len(_groups(n, edges)) <= 1)
    assert_equal(len(connecting_edges(n, edges)), 0)


def test_all_simple_graphs() raises:
    for n in range(6):
        for mask in range(1 << (n * (n - 1) // 2)):
            var edges = List[UndirectedEdge]()
            var bit = 1
            for u in range(n):
                for v in range(u + 1, n):
                    if mask & bit:
                        edges.append(UndirectedEdge(v, u))
                    bit *= 2
            _check(n, edges^)


def test_interleaved_and_parallel() raises:
    _check(
        9,
        [
            UndirectedEdge(4, 4),
            UndirectedEdge(8, 0),
            UndirectedEdge(0, 8),
            UndirectedEdge(7, 3),
            UndirectedEdge(3, 5),
            UndirectedEdge(1, 6),
        ],
    )
    var added = connecting_edges(4097, [])
    assert_equal(len(added), 4096)
    for i in range(len(added)):
        assert_equal(added[i].u, i)
        assert_equal(added[i].v, i + 1)


def test_invalid_graph() raises:
    for n in [-1, Int.max]:
        with assert_raises():
            _ = connecting_edges(n, [])
    for v in [-1, 2]:
        with assert_raises():
            _ = connecting_edges(2, [UndirectedEdge(v, 0)])
        with assert_raises():
            _ = connecting_edges(2, [UndirectedEdge(0, v)])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
