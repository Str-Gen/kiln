from std.collections import Set
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    DirectedGraph,
    breadth_first_search,
    strongly_connected_components,
    topological_order,
)


def _check[G: DirectedGraph](g: G) raises:
    var n = g.vertex_count()
    var reach = List[List[Int]]()
    for u in range(n):
        var one = breadth_first_search(g, u)
        reach.append(one.distances.copy())
    var s = strongly_connected_components(g)
    var count = len(s.components)
    var position = List[Int](length=count, fill=-1)
    var order = topological_order(s.condensation)
    assert_equal(len(order), count)
    for i in range(count):
        position[order[i]] = i
    var expected = Set[Tuple[Int, Int]]()
    for u in range(n):
        var a = s.component_ids[u]
        assert_true(u in s.components[a])
        for v in range(n):
            assert_equal(
                a == s.component_ids[v], reach[u][v] >= 0 and reach[v][u] >= 0
            )
        for j in range(g.out_degree(u)):
            var b = s.component_ids[g.neighbor_at(u, j)]
            if a != b:
                expected.add((a, b))
    var actual = Set[Tuple[Int, Int]]()
    for a in range(count):
        var reachable = breadth_first_search(s.condensation, a)
        assert_true(len(s.components[a]) > 0)
        var u = s.components[a][0]
        for v in range(n):
            assert_equal(
                reachable.distances[s.component_ids[v]] >= 0, reach[u][v] >= 0
            )
        for b in s.condensation.neighbors(a):
            assert_true(a < b)
            assert_true(position[a] < position[b])
            assert_true((a, b) not in actual)
            actual.add((a, b))
    assert_equal(len(actual), len(expected))
    for pair in expected:
        assert_true(pair in actual)


def test_all_duplicated_four_vertex_digraphs_and_isolate() raises:
    _check(CSRGraph(0, []))
    for mask in range(4096):
        var pairs = List[Tuple[Int, Int]]()
        var bit = 0
        for i in range(4):
            pairs.append((i, i))
            for j in range(4):
                if i == j:
                    continue
                if mask & (1 << bit):
                    pairs.append((i, j))
                    pairs.append((i, j))
                bit += 1
        _check(CSRGraph(5, pairs))
        pairs.reverse()
        _check(CSRGraph(5, pairs))


@fieldwise_init
struct _Measured(DirectedGraph):
    var graph: CSRGraph
    var reads: ArcPointer[Int]

    def vertex_count(self) -> Int:
        return self.graph.vertex_count()

    def out_degree(self, u: Int) raises -> Int:
        return self.graph.out_degree(u)

    def neighbor_at(self, u: Int, i: Int) raises -> Int:
        self.reads[] += 1
        return self.graph.neighbor_at(u, i)


def test_many_arcs_between_components() raises:
    var edges = List[Tuple[Int, Int]]()
    for i in range(32768):
        edges.append((i % 3, (i % 2) + 3))
    for p in [(0, 1), (1, 2), (2, 0), (3, 4), (4, 3)]:
        edges.append(p)
    var graph = _Measured(CSRGraph(8, edges), ArcPointer(0))
    var s = strongly_connected_components(graph)
    assert_equal(len(s.components), 5)
    assert_equal(s.condensation.edge_count(), 1)
    assert_equal(
        s.condensation.neighbor_at(s.component_ids[0], 0), s.component_ids[3]
    )
    assert_true(graph.reads[] >= len(edges) and graph.reads[] <= 4 * len(edges))
    var clone = s.copy()
    clone.condensation.add_edge(0, 0)
    assert_equal(s.condensation.edge_count(), 1)


@fieldwise_init
struct _ReportedDegree(DirectedGraph):
    var degree: Int

    def vertex_count(self) -> Int:
        return 2

    def out_degree(self, u: Int) raises -> Int:
        return self.degree if u else 1

    def neighbor_at(self, u: Int, i: Int) raises -> Int:
        raise Error("neighbor accessed before size checks")


def test_reject_oversized_transpose_before_reading_neighbors() raises:
    for reported in [-1, Int.max, Int.max // 16]:
        with assert_raises(contains="invalid SCC edge count"):
            _ = strongly_connected_components(_ReportedDegree(reported))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
