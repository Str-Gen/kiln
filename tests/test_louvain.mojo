from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    CommunityGraph,
    CommunityError,
    WeightedEdge,
    LouvainStatus,
    louvain_clustering,
)


def test_two_dense_components_and_an_isolate() raises:
    var edges = List[WeightedEdge]()
    for base in [0, 5]:
        for i in range(5):
            for j in range(i):
                edges.append(WeightedEdge(base + i, base + j, 9))
    edges.append(WeightedEdge(0, 5, 1))
    var g = CommunityGraph(11, edges)
    var answer = louvain_clustering(g)
    var expected = [0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 2]
    assert_equal(answer.labels, expected)
    assert_equal(answer.count, 3)
    assert_equal(answer.quality, g.modularity(expected))
    assert_equal(answer.status, LouvainStatus.stable)
    assert_true(answer.moves >= 8)
    assert_true(answer.levels >= 2)
    assert_equal(len(answer.trace), answer.passes + 1)
    assert_equal(answer.trace[answer.passes], answer.quality)


def test_order_independence_and_monotone_trace() raises:
    for n in range(2, 54):
        var edges = List[WeightedEdge]()
        var backwards = List[WeightedEdge]()
        for i in range(n):
            for j in range(4):
                edges.append(
                    WeightedEdge(i, (i * 7 + j * j) % n, Int64(1 + (i + j) % 7))
                )
        for k in range(len(edges)):
            ref e = edges[len(edges) - 1 - k]
            backwards.append(WeightedEdge(e.destination, e.source, e.weight))
        var g = CommunityGraph(n, edges)
        var a = louvain_clustering(g)
        var b = louvain_clustering(CommunityGraph(n, backwards))
        assert_equal(a.labels, b.labels)
        assert_equal(a.trace, b.trace)
        assert_equal(a.status, LouvainStatus.stable)
        assert_equal(g.modularity(a.labels), a.quality)
        for k in range(1, len(a.trace)):
            assert_true(a.trace[k] >= a.trace[k - 1])
        var next = 0
        for v in a.labels:
            assert_true(v >= 0 and v <= next)
            if v == next:
                next += 1
        assert_equal(next, a.count)


def test_ties_and_budgets() raises:
    var edges = [
        WeightedEdge(0, 2, 1),
        WeightedEdge(0, 1, 1),
        WeightedEdge(1, 1, 9),
        WeightedEdge(2, 2, 9),
        WeightedEdge(3, 4, 10),
    ]
    var g = CommunityGraph(5, edges)
    var a = louvain_clustering(g, max_passes=1)
    assert_equal(a.status, LouvainStatus.pass_limit)
    assert_equal(a.passes, 1)
    assert_equal(a.labels[0], a.labels[1])
    assert_equal(a.quality, g.modularity(a.labels))
    var b = louvain_clustering(g, max_levels=1)
    assert_equal(b.status, LouvainStatus.level_limit)
    assert_equal(b.levels, 1)
    assert_equal(b.quality, g.modularity(b.labels))
    with assert_raises(error=CommunityError.invalid_budget):
        _ = louvain_clustering(g, max_passes=Int.max)
    with assert_raises(error=CommunityError.invalid_budget):
        _ = louvain_clustering(g, max_passes=0)
    with assert_raises(error=CommunityError.invalid_budget):
        _ = louvain_clustering(g, max_levels=-1)


def test_empty_mass_and_sub_ulp_gain() raises:
    var edges = List[WeightedEdge]()
    for n in [0, 1, 6]:
        var a = louvain_clustering(CommunityGraph(n, edges))
        assert_equal(a.count, n)
        assert_equal(a.quality, 0.0)
        assert_equal(a.passes, 0)
        assert_equal(a.status, LouvainStatus.stable)
    var large = Int64(1) << 60
    edges.append(WeightedEdge(0, 0, large))
    edges.append(WeightedEdge(3, 3, large))
    edges.append(WeightedEdge(1, 2, 1))
    var b = louvain_clustering(CommunityGraph(4, edges))
    var expected = [0, 1, 1, 2]
    assert_equal(b.labels, expected)
    assert_equal(b.quality, 0.5)
    assert_equal(b.moves, 1)


def _numerator(edges: List[WeightedEdge], groups: List[Int]) -> Int:
    # Independent from move arithmetic. Rebuild all five totals.
    var degrees: List[Int] = [0, 0, 0, 0, 0]
    var within = 0
    for e in edges:
        degrees[groups[e.source]] += 1
        degrees[groups[e.destination]] += 1
        within += Int(groups[e.source] == groups[e.destination])
    var value = 4 * len(edges) * within
    for v in degrees:
        value -= v * v
    return value


def test_first_sweep_on_all_simple_five_vertex_graphs() raises:
    for mask in range(1024):
        var edges = List[WeightedEdge]()
        var bit = 1
        for i in range(5):
            for j in range(i):
                if mask & bit:
                    edges.append(WeightedEdge(i, j, 1))
                bit *= 2
        var labels: List[Int] = [0, 1, 2, 3, 4]
        var moves = 0
        for v in range(5):
            var old = labels[v]
            var best = old
            var start = _numerator(edges, labels)
            var top = start
            for edge in edges:
                if edge.source != v and edge.destination != v:
                    continue
                var c = labels[edge.source + edge.destination - v]
                labels[v] = c
                var trial = _numerator(edges, labels)
                if trial > top or (trial == top and top > start and c < best):
                    best = c
                    top = trial
            labels[v] = best
            moves += Int(best != old)
        var a = louvain_clustering(CommunityGraph(5, edges), max_passes=1)
        assert_equal(a.moves, moves)
        for i in range(5):
            for j in range(i):
                assert_equal(labels[i] == labels[j], a.labels[i] == a.labels[j])


def test_higher_level_improves_path_partition() raises:
    var edges = List[WeightedEdge]()
    for i in range(63):
        edges.append(WeightedEdge(i, i + 1, 1))
    var g = CommunityGraph(64, edges)
    var first = louvain_clustering(g, max_levels=1)
    var whole = louvain_clustering(g)
    assert_true(first.quality < whole.quality)
    assert_true(first.count > whole.count)
    assert_true(whole.levels >= 3)
    assert_equal(whole.quality, g.modularity(whole.labels))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
