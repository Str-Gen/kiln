"""Unweighted closeness. See docs/blue1/closeness_centrality.md."""

from std.sys import size_of
from .graph import AdjacencyListGraph, DirectedGraph, _MAX_EDGES
from .undirected_components import UndirectedEdge


comptime _Sum = SIMD[DType.int128, 1]


@fieldwise_init
struct ClosenessScore(ImplicitlyCopyable):
    """Owned reachable count (excluding self), exact hop sum and scores.

    For r reachable others and sum S, local is r/S, adjusted multiplies
    local by r/(n-1). Only when all others are reachable are reciprocal
    and normalized nonzero (1/S and local). All scores are zero at r=0.
    """

    var reachable: Int
    var distance_sum: _Sum
    var reciprocal: Float64
    var normalized: Float64
    var local: Float64
    var adjusted: Float64


def _check_size(n: Int) raises:
    if n < 0 or n > Int.max // size_of[ClosenessScore]():
        raise Error("invalid closeness result size")


def closeness_centrality[
    G: DirectedGraph
](graph: G) raises -> List[ClosenessScore]:
    """Own outgoing scores in vertex order. Borrow stable unweighted graph.

    Require dense IDs and O(1) row queries. Reject invalid sizes, degrees
    and neighbors. Empty returns []. O(V+1) space and O(1+V*(V+E))
    worst-case time. Each search only scans reachable vertices and arcs.
    """
    var n = graph.vertex_count()
    _check_size(n)
    var scores = List[ClosenessScore](capacity=n)
    var queue = List[Int](capacity=n)
    var dist = List[Int](length=n, fill=-1)
    for s in range(n):
        queue.clear()
        queue.append(s)
        dist[s] = 0
        var head = 0
        var total = _Sum(0)
        while head < len(queue):
            var u = queue[head]
            head += 1
            var degree = graph.out_degree(u)
            if degree < 0 or degree > _MAX_EDGES:
                raise Error("invalid closeness outdegree")
            for i in range(degree):
                var v = graph.neighbor_at(u, i)
                if v < 0 or v >= n:
                    raise Error("closeness neighbor outside graph")
                if dist[v] < 0:
                    dist[v] = dist[u] + 1
                    total += _Sum(dist[v])
                    queue.append(v)
        for v in queue:
            dist[v] = -1

        var r = len(queue) - 1
        if r == 0:
            scores.append(ClosenessScore(0, 0, 0, 0, 0, 0))
            continue
        var denom = Float64(total)
        var local = Float64(r) / denom
        var adjusted = local * (Float64(r) / Float64(n - 1))
        var complete = r == n - 1
        scores.append(
            ClosenessScore(
                r,
                total,
                1.0 / denom if complete else Float64(0),
                local if complete else Float64(0),
                local,
                adjusted,
            )
        )
    return scores^


def closeness_centrality(
    n: Int, edges: List[UndirectedEdge]
) raises -> List[ClosenessScore]:
    """Own scores for borrowed undirected pairs. Empty gives [].

    Reject invalid sizes and endpoints. Loops and repeats have no effect.
    O(1+V*(V+E)) worst-case time, O(V+E+1) space including adjacency.
    """
    _check_size(n)
    if len(edges) > _MAX_EDGES // 2:
        raise Error("too many undirected edges")
    for e in edges:
        if e.u < 0 or e.u >= n or e.v < 0 or e.v >= n:
            raise Error("invalid undirected endpoint")
    var graph = AdjacencyListGraph(n)
    for e in edges:
        graph.add_edge(e.u, e.v)
        graph.add_edge(e.v, e.u)
    return closeness_centrality(graph)
