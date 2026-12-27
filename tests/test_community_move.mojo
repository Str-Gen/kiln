from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    CommunityGraph,
    CommunityError,
    CommunityPartition,
    WeightedEdge,
)


def test_every_single_move_against_rescoring() raises:
    var edges = [
        WeightedEdge(0, 0, 5),
        WeightedEdge(0, 1, 2),
        WeightedEdge(1, 0, 3),
        WeightedEdge(2, 0, 1),
        WeightedEdge(2, 3, 4),
        WeightedEdge(1, 3, 2),
        WeightedEdge(3, 3, 9),
    ]
    var g = CommunityGraph(5, edges)
    for code in range(243):
        var x = code
        var labels = List[Int]()
        for _ in range(5):
            labels.append(x % 3)
            x //= 3
        var a = CommunityPartition(g, labels)
        for v in range(5):
            for dst in range(5):
                var before = a.quality()
                var gain = a.move_gain(v, dst)
                assert_equal(a.quality(), before)
                assert_equal(a.labels()[v], labels[v])
                var old = labels[v]
                labels[v] = dst
                var q = g.modularity(labels)
                assert_true(abs(q - before - gain) < 3e-16)
                assert_equal(a.move(v, dst), gain)
                assert_equal(a.quality(), q)
                assert_equal(a.labels()[v], dst)
                labels[v] = old
                _ = a.move(v, old)
                assert_equal(a.quality(), before)


def test_copy_and_errors() raises:
    var edges = [WeightedEdge(0, 1, 1)]
    var labels = [0, 1]
    var a = CommunityPartition(CommunityGraph(2, edges), labels)
    var b = a.copy()
    labels[0] = 1
    assert_equal(a.move(0, 1), 0.5)
    assert_equal(a.quality(), 0.0)
    assert_equal(b.quality(), -0.5)
    assert_equal(b.labels()[0], 0)
    with assert_raises(error=CommunityError.invalid_vertex):
        _ = b.move(2, 0)
    with assert_raises(error=CommunityError.invalid_partition):
        _ = b.move(1, -1)
    with assert_raises(error=CommunityError.invalid_partition):
        _ = b.move_gain(1, 2)
    assert_equal(b.quality(), -0.5)


def test_gain_below_score_resolution() raises:
    var large = Int64(1) << 60
    var edges = [
        WeightedEdge(0, 0, large),
        WeightedEdge(3, 3, large),
        WeightedEdge(1, 2, 1),
    ]
    var groups = [0, 1, 2, 3]
    var a = CommunityPartition(CommunityGraph(4, edges), groups)
    var q = a.quality()
    assert_true(a.move(2, 1) > 0)
    assert_equal(q, a.quality())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
