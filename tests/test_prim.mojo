from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import (
    WeightedEdge,
    DisjointSet,
    prim,
    kruskal,
    IndexedDijkstraQueue,
)


def check(n: Int, e: List[WeightedEdge]) raises:
    var a = prim(n, e)
    var b = kruskal(n, e)
    assert_equal(a.total_weight, b.total_weight)
    assert_equal(a.component_count, b.component_count)
    var d = DisjointSet(n)
    var sum = Int64(0)
    for i in a.edge_indices:
        var u = e[i].source
        var v = e[i].destination
        assert_false(d.same(u, v))
        _ = d.merge(u, v)
        sum += e[i].weight
    assert_equal(sum, a.total_weight)
    for edge in e:
        assert_true(d.same(edge.source, edge.destination))
    for mask in range(1 << len(e)):
        var f = DisjointSet(n)
        var cost = Int64(0)
        var count = 0
        for j in range(len(e)):
            if (mask >> j) & 1:
                _ = f.merge(e[j].source, e[j].destination)
                cost += e[j].weight
                count += 1
        if (
            count == len(a.edge_indices)
            and f.component_count() == a.component_count
        ):
            assert_true(cost >= sum)


def test_forests() raises:
    check(0, [])
    for code in range(729):
        var x = code
        var edges = List[WeightedEdge]()
        for u in range(4):
            for v in range(u + 1, 4):
                if x % 3:
                    edges.append(WeightedEdge(v, u, Int64(4 * (x % 3) - 6)))
                x //= 3
        check(5, edges)
    check(
        3,
        [WeightedEdge(1, 1, -9), WeightedEdge(0, 1, 2), WeightedEdge(1, 0, 1)],
    )
    with assert_raises():
        _ = prim(1, [WeightedEdge(-1, 0, 0)])
    var path: List[WeightedEdge] = [
        WeightedEdge(0, 1, Int64.max),
        WeightedEdge(1, 2, 1),
    ]
    with assert_raises():
        _ = prim(3, path)
    path.append(WeightedEdge(2, 3, Int64.min))
    assert_equal(prim(4, path).total_weight, Int64(0))


def _shaped(shape: Int, n: Int) -> List[WeightedEdge]:
    # Shape zero is a random multigraph with zero weights. Shape one makes
    # each spine vertex decrease every later key, the binary heap's worst case.
    var edges = List[WeightedEdge]()
    if shape:
        for u in range(n):
            if u + 1 < n:
                edges.append(WeightedEdge(u, u + 1, 1))
            for v in range(n - 1, u + 1, -1):
                edges.append(
                    WeightedEdge(u, v, Int64(3 * n * n - 2 * n * u - v))
                )
        return edges^
    var state = UInt64(n + 977)
    for _ in range(4 * n):
        state = state * 6364136223846793005 + 1442695040888963407
        var u = Int((state >> 33) % UInt64(n))
        var v = Int((state >> 17) % UInt64(n))
        edges.append(WeightedEdge(u, v, Int64((state >> 48) % 6)))
    return edges^


def test_queue_choice_keeps_the_forest() raises:
    for shape in range(2):
        for n in [1, 2, 3, 17, 64, 65, 150]:
            var edges = _shaped(shape, n)
            for i in range(len(edges)):
                edges[i].weight -= 3
            var a = prim(n, edges)
            var b = prim[IndexedDijkstraQueue](n, edges)
            assert_equal(a.edge_indices, b.edge_indices)
            assert_equal(a.total_weight, b.total_weight)
            assert_equal(a.component_count, b.component_count)
            assert_equal(a.total_weight, kruskal(n, edges).total_weight)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
