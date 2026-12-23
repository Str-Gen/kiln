from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import UndirectedEdge, bipartite


def test_exhaustive() raises:
    for mask in range(1024):
        var edges = List[UndirectedEdge]()
        var bit = 1
        for u in range(4):
            for v in range(u, 4):
                if mask & bit:
                    edges.append(UndirectedEdge(u, v))
                bit *= 2
        var possible = False
        for code in range(16):
            var ok = True
            for e in edges:
                if ((code >> e.u) & 1) == ((code >> e.v) & 1):
                    ok = False
            possible = possible or ok
        var result = bipartite(4, edges)
        var cycle = result.odd_cycle.copy()
        assert_equal(len(cycle) == 0, possible)
        if possible:
            assert_equal(len(result.colors), 4)
            for e in edges:
                assert_equal(result.colors[e.u] + result.colors[e.v], 1)
        else:
            assert_equal(len(result.colors), 0)
            assert_equal(len(cycle) % 2, 0)
            assert_equal(cycle[0], cycle[len(cycle) - 1])
            var seen = List[Bool](length=4, fill=False)
            for i in range(len(cycle) - 1):
                var u = cycle[i]
                var v = cycle[i + 1]
                assert_false(seen[u])
                seen[u] = True
                var found = False
                for e in edges:
                    if (e.u == u and e.v == v) or (e.v == u and e.u == v):
                        found = True
                assert_true(found)
    assert_equal(len(bipartite(0, []).colors), 0)
    with assert_raises():
        _ = bipartite(1, [UndirectedEdge(1, 0)])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
