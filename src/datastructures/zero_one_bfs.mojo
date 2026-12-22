"""Linear shortest paths on binary weights. See docs/blue1/zero_one_bfs.md."""

from std.collections import Deque, ImmSpan
from .weighted_graph_algorithms import (
    WeightedEdge,
    DijkstraResult,
    _check_weighted_input,
    _weighted_adjacency,
)


def zero_one_bfs(
    n: Int, edges: List[WeightedEdge], source: Int
) raises -> DijkstraResult:
    """Borrow a List as for Span. Return distances, parents and original edge IDs.
    """
    return zero_one_bfs(n, Span(edges), source)


def zero_one_bfs(
    n: Int, edges: ImmSpan[WeightedEdge, _], source: Int
) raises -> DijkstraResult:
    """Directed distances from source. Require 0 or 1 on every edge.

    Validate IDs, source and dimensions before allocation. Empty graphs
    have no valid source. Use -1 for unreachable vertices and absent
    parents. O(1+V+E) time and space. Owned output, no mutation.
    """
    _check_weighted_input[nonnegative=True](n, edges)
    if source < 0 or source >= n:
        raise Error("invalid zero-one source")
    for e in edges:
        if e.weight > 1:
            raise Error("expected binary weights")
    var offsets, ids = _weighted_adjacency(n, edges)
    var dist = List[Int64](length=n, fill=-1)
    var parents = List[Int](length=n, fill=-1)
    var incoming = List[Int](length=n, fill=-1)
    var settled = List[Bool](length=n, fill=False)
    var q = Deque[Int](capacity=4, min_capacity=4, shrink=False)
    dist[source] = 0
    q.append(source)
    while len(q):
        var u = q.popleft()
        if settled[u]:
            continue
        settled[u] = True
        for j in range(offsets[u], offsets[u + 1]):
            var id = ids[j]
            var v = edges[id].destination
            var weight = edges[id].weight
            var candidate = dist[u] + weight
            if settled[v] or (dist[v] >= 0 and dist[v] <= candidate):
                continue
            dist[v] = candidate
            parents[v] = u
            incoming[v] = id
            if weight:
                q.append(v)
            else:
                q.appendleft(v)
    return DijkstraResult(dist^, parents^, incoming^)
