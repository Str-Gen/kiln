from std.collections import Deque, Set
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    DirectedGraph,
    breadth_first_search,
    multi_source_bfs,
)


def _check[G: DirectedGraph](g: G, sources: List[Int]) raises:
    var n = g.vertex_count()
    var best = List[Int](length=n, fill=-1)
    var owner = best.copy()
    var parent = best.copy()
    for s in sources:
        var single = breadth_first_search(g, s)
        for v in range(n):
            var d = single.distances[v]
            if d >= 0 and (best[v] == -1 or d < best[v]):
                best[v] = d
                owner[v] = s
                parent[v] = single.parents[v]
    var got = multi_source_bfs(g, sources)
    assert_equal(got.distances, best)
    assert_equal(got.owners, owner)
    assert_equal(got.parents, parent)

    var pending = Deque[Int]()
    var visited = Set[Int]()
    for s in sources:
        if s not in visited:
            pending.append(s)
            visited.add(s)
    var count = 0
    while len(pending):
        var u = pending.popleft()
        assert_equal(got.order[count], u)
        count += 1
        for i in range(g.out_degree(u)):
            var v = g.neighbor_at(u, i)
            if v not in visited:
                pending.append(v)
                visited.add(v)
    assert_equal(len(got.order), count)
    for v in range(n):
        var path = got.path_to(v)
        assert_equal(len(path), best[v] + 1)
        if len(path):
            assert_equal(path[0], owner[v])
            assert_equal(path[len(path) - 1], v)
        for i in range(1, len(path)):
            var u = path[i - 1]
            var found = False
            for j in range(g.out_degree(u)):
                if g.neighbor_at(u, j) == path[i]:
                    found = True
            assert_true(found)
            assert_equal(best[path[i]], i)
            assert_equal(owner[path[i]], owner[v])


def test_exhaustive_sources_and_graphs() raises:
    _check(CSRGraph(0, []), [])
    for mask in range(512):
        var arcs = List[Tuple[Int, Int]]()
        for i in range(9):
            if mask & (1 << i):
                arcs.append((i // 3, i % 3))
        var g = CSRGraph(3, arcs)
        _check(g, [])
        for a in range(3):
            _check(g, [a])
            for b in range(3):
                _check(g, [a, b, a])
                for c in range(3):
                    _check(g, [a, b, c])


def test_ties_and_detached_paths() raises:
    var g = AdjacencyListGraph(9)
    for a in [
        (1, 5),
        (1, 3),
        (1, 5),
        (4, 7),
        (3, 6),
        (5, 6),
        (7, 6),
        (6, 2),
        (6, 6),
    ]:
        g.add_edge(a[0], a[1])
    _check(g, [1, 4, 1])
    _check(g, [4, 1])
    var r = multi_source_bfs(g, [1, 4, 1])
    g.add_edge(4, 2)
    assert_equal(r.order, [1, 4, 5, 3, 7, 6, 2])
    var p = r.path_to(2)
    assert_equal(p, [1, 5, 6, 2])
    p[0] = 0
    assert_equal(r.path_to(2), [1, 5, 6, 2])
    assert_equal(multi_source_bfs(g, [4, 1]).path_to(6), [4, 7, 6])


def test_repeated_roots_and_rejections() raises:
    var g = CSRGraph(3, [(1, 0)])
    var roots = List[Int](length=65537, fill=1)
    var result = multi_source_bfs(g, roots)
    assert_equal(result.order, [1, 0])
    for bad in [Int.min, -1, 3, Int.max]:
        roots[len(roots) - 1] = bad
        with assert_raises():
            _ = multi_source_bfs(g, roots)
        with assert_raises():
            _ = result.path_to(bad)
    with assert_raises():
        _ = multi_source_bfs(CSRGraph(0, []), [0])


def test_malformed_path_fields_never_index_outside_buffers() raises:
    var g = CSRGraph(3, [(0, 1), (1, 2)])
    var r = multi_source_bfs(g, [0])
    r.parents[2] = Int.max
    with assert_raises():
        _ = r.path_to(2)
    r.parents[2] = 2
    with assert_raises():
        _ = r.path_to(2)
    r.distances[2] = Int.max
    with assert_raises():
        _ = r.path_to(2)
    r.distances[2] = 2
    r.parents.clear()
    with assert_raises():
        _ = r.path_to(2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
