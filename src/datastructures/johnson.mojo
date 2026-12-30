"""Sparse all-pairs paths. See docs/blue1/johnson.md."""
from std.collections import Span
from std.sys import size_of
from .dijkstra_queue import (
    FibonacciDijkstraQueue,
    VertexQueuePolicy,
    _PolicyQueue,
)
from .weighted_graph_algorithms import WeightedEdge, _check_weighted_input
from .floyd_warshall import FloydWarshallResult, _negative_result


def johnson[
    Queue: VertexQueuePolicy = FibonacciDijkstraQueue
](n: Int, edges: List[WeightedEdge]) raises -> FloydWarshallResult:
    """Checked all-pairs distances and next hops, or a negative-cycle flag.

    O(1+V² log(V+1)+VE) worst-case time and O(1+V²+E) space with the
    default Fibonacci queue. IndexedDijkstraQueue selects a binary heap,
    taking O(1+V(V+E) log(V+1)). The queue never changes the result.
    """
    comptime Wide = SIMD[DType.int128, 1]
    _check_weighted_input(n, Span(edges))
    if n and n > Int.max // size_of[Wide]() // n:
        raise Error("matrix too large")
    var h = List[Wide](length=n, fill=0)
    for i in range(n):
        var changed = False
        var prev = h.copy()
        for e in edges:
            var x = prev[e.source] + Wide(e.weight)
            if x < h[e.destination]:
                h[e.destination] = x
                changed = True
        if not changed:
            break
        if i == n - 1:
            return _negative_result(n)
    var incoming = List[List[Int]]()
    for _ in range(n):
        incoming.append(List[Int]())
    for i in range(len(edges)):
        incoming[edges[i].destination].append(i)
    var costs = List[Int64](length=n * n, fill=0)
    var reach = List[Bool](length=n * n, fill=False)
    var vertices = List[Int](length=n * n, fill=-1)
    var ids = vertices.copy()
    # One reverse search per destination keeps all next hops in one tree.
    # Each search drains the queue, so the next can reuse its storage.
    var q = _PolicyQueue[Wide, Queue](n)
    for t in range(n):
        var d = List[Wide](length=n, fill=Wide.max)
        d[t] = 0
        q.improve(t, 0)
        while len(q):
            var v = q.pop_min().id
            var cost = d[v] - h[v] + h[t]
            if cost < Wide(Int64.min) or cost > Wide(Int64.max):
                raise Error("distance overflow")
            costs[v * n + t] = Int64(cost)
            reach[v * n + t] = True
            for i in incoming[v]:
                var u = edges[i].source
                var candidate = d[v] + Wide(edges[i].weight) + h[u] - h[v]
                if candidate < d[u]:
                    q.improve(u, candidate)
                    d[u] = candidate
                    vertices[u * n + t] = v
                    ids[u * n + t] = i
    return FloydWarshallResult(n, False, costs^, reach^, vertices^, ids^)
