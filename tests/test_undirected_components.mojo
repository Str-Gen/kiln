from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import UndirectedEdge, connected_components, DisjointSet
from std.collections.deque import Deque


def test_partitions() raises:
    for mask in range(1024):
        var edges = List[UndirectedEdge]()
        var d = DisjointSet(5)
        var bit = 1
        for u in range(5):
            for v in range(u + 1, 5):
                if mask & bit:
                    edges.append(UndirectedEdge(v, u))
                    _ = d.merge(u, v)
                bit *= 2
        var labels = connected_components(5, edges)
        for u in range(5):
            var q = Deque[Int]()
            var seen = List[Bool](length=5, fill=False)
            q.append(u)
            seen[u] = True
            while len(q):
                var x = q.popleft()
                for e in edges:
                    if e.u == x or e.v == x:
                        var y = e.v if e.u == x else e.u
                        if not seen[y]:
                            seen[y] = True
                            q.append(y)
            for v in range(5):
                assert_equal(labels[u] == labels[v], d.same(u, v))
                assert_equal(labels[u] == labels[v], seen[v])


def test_boundary() raises:
    assert_equal(
        connected_components(
            4,
            [UndirectedEdge(2, 0), UndirectedEdge(0, 2), UndirectedEdge(1, 1)],
        ),
        [0, 1, 0, 2],
    )
    assert_equal(len(connected_components(0, [])), 0)
    for n in [-1, Int.max]:
        with assert_raises():
            _ = connected_components(n, [])
    for v in [-1, 3]:
        with assert_raises():
            _ = connected_components(3, [UndirectedEdge(1, v)])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
