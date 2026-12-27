"""Time scoring, trial moves, contraction and complete clustering."""
from std.benchmark import keep
from datastructures import (
    CommunityGraph,
    CommunityPartition,
    WeightedEdge,
    louvain_clustering,
)
from value_timing import header, measure


def _run(n: Int) raises:
    var edges = List[WeightedEdge]()
    var labels = List[Int](capacity=n)
    for i in range(n):
        labels.append(i // 4)
        for j in range((i // 8) * 8, i):
            edges.append(WeightedEdge(i, j, 2))
            edges.append(WeightedEdge(j, i, 3))
    var g = CommunityGraph(n, edges)
    var groups = CommunityPartition(g, labels)

    def score() raises {g, labels} -> UInt64:
        var q = g.modularity(labels)
        keep(q)
        return UInt64(Int((1 + q) * 1e6 + 0.5))

    def moves() raises {groups, n} -> UInt64:
        var total = Float64(0)
        for v in range(n):
            total += groups.move_gain(v, (v // 4) ^ 1)
        keep(total)
        return UInt64(Int((1 + total) * 1e6 + 0.5))

    def coarsen() raises {groups} -> UInt64:
        var c = groups.contract()
        keep(c)
        return UInt64(c.graph.vertex_count() + c.graph.edge_count())

    def cluster() raises {g} -> UInt64:
        var result = louvain_clustering(g)
        keep(result)
        return UInt64(Int((1 + result.quality) * 1e6 + 0.5))

    for j in range(-2, 7):
        measure(0, n, 1, j, score)
        measure(1, n, 1, j, moves)
        measure(2, n, 1, j, coarsen)
        measure(3, n, 1, j, cluster)


def main() raises:
    header()
    for n in [8, 64, 256, 1024, 4096]:
        _run(n)
