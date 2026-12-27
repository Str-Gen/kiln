from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    CommunityGraph,
    CommunityPartition,
    CommunityError,
    WeightedEdge,
)


def test_coalescence_mapping_and_isolates() raises:
    var edges = [
        WeightedEdge(0, 1, 2),
        WeightedEdge(0, 0, 3),
        WeightedEdge(1, 2, 6),
        WeightedEdge(3, 0, 4),
        WeightedEdge(3, 2, 1),
    ]
    var graph = CommunityGraph(5, edges)
    var groups = [4, 4, 0, 0, 2]
    var a = CommunityPartition(graph, groups)
    var c = a.contract()
    assert_equal(c.graph.vertex_count(), 3)
    assert_equal(c.graph.edge_count(), 3)
    assert_equal(c.graph.total_weight(), Int64(16))
    var expected = [0, 0, 1, 1, 2]
    for i in range(5):
        assert_equal(c.mapping()[i], expected[i])
    var mass = List[Int64](length=9, fill=0)
    for edge in c.graph.edges():
        assert_true(edge.source <= edge.destination)
        mass[3 * edge.source + edge.destination] += edge.weight
    assert_equal(mass[0], Int64(5))
    assert_equal(mass[1], Int64(10))
    assert_equal(mass[4], Int64(1))
    var single = [0, 1, 2]
    assert_equal(c.graph.modularity(single), a.quality())
    for i in range(27):
        var next = [i % 3, i // 3 % 3, i // 9]
        var lifted = c.expand(next)
        assert_equal(graph.modularity(lifted), c.graph.modularity(next))
    with assert_raises(error=CommunityError.invalid_partition):
        _ = c.expand(groups)
    single[1] = 3
    with assert_raises(error=CommunityError.invalid_partition):
        _ = c.expand(single)


def test_empty_and_zero_weight() raises:
    var edges = List[WeightedEdge]()
    var empty = List[Int]()
    var c = CommunityPartition(CommunityGraph(0, edges), empty).contract()
    assert_equal(c.graph.vertex_count(), 0)
    assert_equal(len(c.expand(empty)), 0)
    var labels = [1, 1, 1, 0]
    var zero = CommunityPartition(CommunityGraph(4, edges), labels).contract()
    assert_equal(zero.graph.vertex_count(), 2)
    assert_equal(zero.graph.edge_count(), 0)
    var coarse = [1, 0]
    assert_equal(zero.expand(coarse), labels)


def test_repeated_contraction_preserves_every_score() raises:
    var edges = List[WeightedEdge]()
    var labels = List[Int]()
    for i in range(61):
        labels.append(i % 13)
        for k in range(7):
            edges.append(WeightedEdge(i, (17 * i + 31 * k) % 61, Int64(1 + k)))
    var g = CommunityGraph(61, edges)
    var c = CommunityPartition(g, labels).contract()
    var second = List[Int]()
    for i in range(13):
        second.append(4 - i % 5)
    var d = CommunityPartition(c.graph, second).contract()
    for code in range(32):
        var last = List[Int]()
        for i in range(5):
            last.append((code >> i) & 1)
        var expanded = c.expand(d.expand(last))
        assert_equal(g.modularity(expanded), d.graph.modularity(last))
    assert_equal(g.total_weight(), d.graph.total_weight())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
