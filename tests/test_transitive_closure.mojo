from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    AdjacencyListGraph,
    transitive_closure,
    breadth_first_search,
)


def test_walks() raises:
    for n in [0, 1, 7, 63, 64, 65, 129]:
        var g = AdjacencyListGraph(n)
        for i in range(n - 1):
            g.add_edge(i, (i * 7 + 1) % (n - 1))
            if i % 4 == 0:
                g.add_edge(i, i)
            if i % 3 == 0:
                g.add_edge(i, 0)
        var a = transitive_closure(g)
        var b = transitive_closure(g.to_csr(), True)
        assert_equal(len(a), n)
        for i in range(n):
            var dist = breadth_first_search(g, i).distances.copy()
            var cycle = False
            for u in range(n):
                if dist[u] >= 0:
                    for k in range(g.out_degree(u)):
                        if g.neighbor_at(u, k) == i:
                            cycle = True
            for j in range(n):
                assert_equal(a[i].test(j), cycle if i == j else dist[j] >= 0)
                assert_equal(b[i].test(j), dist[j] >= 0)


def test_workspace_limit() raises:
    # Validate the quadratic layout without allocating an enormous graph.
    from datastructures.transitive_closure import _check_reachability_size

    for n in [0, 1, 63, 64, 65, 1 << 32]:
        _check_reachability_size(n)
    for n in [-1, 1 << 33, Int.max]:
        with assert_raises():
            _check_reachability_size(n)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
