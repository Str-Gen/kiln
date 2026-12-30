"""Signed DAG paths. See docs/blue1/dag_paths.md."""
from .weighted_graph_algorithms import (
    WeightedEdge,
    BellmanFordResult,
    _check_weighted_input,
    _weighted_adjacency,
    _signed_paths,
)


def dag_shortest_paths(
    n: Int, edges: List[WeightedEdge], source: Int
) raises -> BellmanFordResult:
    """Single-source shortest paths in a DAG, as in CLRS §22.2.

    The same as dag_paths, including O(V+E+1) worst-case time and space
    and the error for any cycle.
    """
    return dag_paths(n, edges, source)


def dag_paths(
    n: Int, edges: List[WeightedEdge], source: Int
) raises -> BellmanFordResult:
    """Relax in topological order, rejecting any cycle in O(V+E+1)."""
    _check_weighted_input(n, Span(edges))
    if source < 0 or source >= n:
        raise Error("invalid source")
    var offsets, ids = _weighted_adjacency(n, Span(edges))
    var degree = List[Int](length=n, fill=0)
    for e in edges:
        degree[e.destination] += 1
    var ready = List[Int]()
    for u in range(n):
        if degree[u] == 0:
            ready.append(u)
    comptime Wide = SIMD[DType.int128, 1]
    var dist = List[Wide](length=n, fill=Wide.max)
    dist[source] = 0
    var parent = List[Int](length=n, fill=-1)
    var witness = List[Int](length=n, fill=-1)
    var processed = 0
    while len(ready):
        var u = ready.pop()
        processed += 1
        for j in range(offsets[u], offsets[u + 1]):
            var i = ids[j]
            var v = edges[i].destination
            if dist[u] != Wide.max:
                var candidate = dist[u] + Wide(edges[i].weight)
                if candidate < dist[v]:
                    dist[v] = candidate
                    parent[v] = u
                    witness[v] = i
            degree[v] -= 1
            if degree[v] == 0:
                ready.append(v)
    if processed != n:
        raise Error("expected an acyclic graph")
    return _signed_paths(dist, parent^, witness^)
