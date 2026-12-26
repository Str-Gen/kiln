from std.collections import Counter
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    DirectedGraph,
    degree_centrality,
    filtered_graph,
)


def test_all_subgraphs() raises:
    var arcs: List[Tuple[Int, Int]] = [
        (0, 0),
        (0, 1),
        (0, 1),
        (1, 3),
        (1, 3),
        (2, 0),
        (3, 3),
        (3, 2),
    ]
    var g = CSRGraph(5, arcs)
    for bits in range(1 << len(arcs)):
        var dense = List[Int](length=25, fill=0)
        var incoming = Counter[Int]()
        var outgoing = Counter[Int]()
        var mask = List[Bool]()
        var direct = AdjacencyListGraph(5)
        for i in range(len(arcs)):
            var (u, v) = arcs[i]
            var keep = Bool(bits & (1 << i))
            mask.append(keep)
            if keep:
                direct.add_edge(u, v)
                dense[5 * u + v] += 1
                incoming[v] += 1
                outgoing[u] += 1
        var degree = degree_centrality(filtered_graph(g, mask))
        var other = degree_centrality(direct)
        var flat = degree_centrality(direct.to_csr())
        assert_equal(degree.out_degree, other.out_degree)
        assert_equal(degree.in_degree, other.in_degree)
        assert_equal(degree.out_degree, flat.out_degree)
        assert_equal(degree.in_degree, flat.in_degree)
        direct.add_edge(4, 4)
        for v in range(5):
            var total = 0
            for u in range(5):
                total += dense[5 * u + v] + dense[5 * v + u]
            assert_equal(degree.total_degree(v), total)
            assert_equal(degree.in_degree[v], incoming[v])
            assert_equal(degree.out_degree[v], outgoing[v])
            assert_equal(other.total_degree(v), total)


@fieldwise_init
struct _Rows(DirectedGraph):
    var n: Int
    var size: Int
    var to: Int

    def vertex_count(self) -> Int:
        return self.n

    def out_degree(self, v: Int) raises -> Int:
        return self.size

    def neighbor_at(self, v: Int, index: Int) raises -> Int:
        return self.to


def test_shapes() raises:
    var empty = degree_centrality(AdjacencyListGraph())
    assert_equal(len(empty.in_degree), 0)
    with assert_raises():
        _ = empty.total_degree(0)
    var star = degree_centrality(_Rows(17, 2, 4))
    assert_equal(star.total_degree(4), 36)
    with assert_raises():
        _ = star.total_degree(-1)
    for rows in [
        _Rows(-1, 1, 1),
        _Rows(1, -1, 0),
        _Rows(2, 1, 2),
        _Rows(1, 1, -1),
        _Rows(1, Int.max, 0),
    ]:
        with assert_raises():
            _ = degree_centrality(rows)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
