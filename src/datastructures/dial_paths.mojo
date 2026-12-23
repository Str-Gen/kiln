"""Dial shortest paths with a circular FIFO wheel. See docs/blue1/dial_paths.md."""

from std.collections import ImmSpan
from .weighted_graph_algorithms import (
    WeightedEdge,
    DijkstraResult,
    _check_weighted_input,
    _weighted_adjacency,
)
from .bucket_queue import BucketQueue


def dial_paths(
    n: Int, edges: List[WeightedEdge], source: Int, bound: Int
) raises -> DijkstraResult:
    """Borrow a List as for Span. All weights must lie in [0,bound]."""
    return dial_paths(n, Span(edges), source, bound)


def dial_paths(
    n: Int, edges: ImmSpan[WeightedEdge, _], source: Int, bound: Int
) raises -> DijkstraResult:
    """Directed Int64 distances, parent vertices and original edge indices.

    Reject invalid dimensions, source (including empty), endpoints, weight
    bounds, oversized buckets and unrepresentable optima. Unreachable or
    absent gives -1. Own the result. For largest weight W and bucket
    height h, O(1+V*(1+W)+E*h) time and O(1+V+E+W) space.
    """
    _check_weighted_input[nonnegative=True](n, edges)
    if source < 0 or source >= n or bound < 0:
        raise Error("invalid Dial query")
    var w = 0
    for e in edges:
        w = max(w, Int(e.weight))
    if w > bound or w == Int.max:
        raise Error("invalid Dial weight limit")
    var width = w + 1
    var q = BucketQueue[Int](width)
    var offsets, ids = _weighted_adjacency(n, edges)
    var dist = List[Int64](length=n, fill=-1)
    var parents = List[Int](length=n, fill=-1)
    var incoming = List[Int](length=n, fill=-1)
    var settled = List[Bool](length=n, fill=False)
    var overflow = List[Bool](length=n, fill=False)
    var cursor = 0
    q.push(0, source)
    dist[source] = 0
    while len(q):
        while not q.occupied(cursor):
            cursor += 1
            if cursor == width:
                cursor = 0
        var u = q.pop_at(cursor).value
        if settled[u]:
            continue
        settled[u] = True
        for j in range(offsets[u], offsets[u + 1]):
            var id = ids[j]
            var v = edges[id].destination
            if settled[v]:
                continue
            var weight = edges[id].weight
            if weight > Int64.max - dist[u]:
                overflow[v] = True
                continue
            var candidate = dist[u] + weight
            if dist[v] < 0 or candidate < dist[v]:
                dist[v] = candidate
                parents[v] = u
                incoming[v] = id
                q.push(Int(candidate) % width, v)
    for v in range(n):
        if overflow[v] and dist[v] < 0:
            raise Error("shortest distance exceeds Int64.max")
    return DijkstraResult(dist^, parents^, incoming^)
