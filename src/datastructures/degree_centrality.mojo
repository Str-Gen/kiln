"""Unnormalized directed degree counts, including every arc occurrence."""

from .filtered_graph import FilteredGraph
from .graph import (
    CSRGraph,
    AdjacencyListGraph,
    DirectedGraph,
    _MAX_VERTICES,
    _MAX_EDGES,
)


@fieldwise_init
struct DegreeCentrality(Copyable, Movable):
    """Owned in-degree and out-degree per vertex. O(1+V) deep copy.

    A loop contributes to each list. The fields hold raw counts.
    Caller edits can break the size and range invariants.
    """

    var in_degree: List[Int]
    var out_degree: List[Int]

    def total_degree(self, vertex: Int) raises -> Int:
        """Sum both counts in O(1). Raise for an invalid vertex."""
        if vertex < 0 or vertex >= len(self.in_degree):
            raise Error("degree centrality vertex out of range")
        return self.in_degree[vertex] + self.out_degree[vertex]


def degree_centrality[G: DirectedGraph](graph: G) raises -> DegreeCentrality:
    """Count all incoming and outgoing arcs in one traversal.

    Borrow graph unchanged. Reject unrepresentable graph sizes or invalid
    endpoints. O(1+V+E) time for constant-time accessors, O(1+V) storage
    including both result lists. Empty graphs give empty lists.
    """
    var n = graph.vertex_count()
    if n < 0 or n > _MAX_VERTICES:
        raise Error("invalid degree centrality vertex count")
    var incoming = List[Int](length=n, fill=0)
    var outgoing = List[Int](length=n, fill=0)
    comptime if G == CSRGraph:
        ref packed = rebind[CSRGraph](graph)
        # CSR has already validated the endpoints. Avoid locating the
        # row again for each arc and visit its destinations contiguously.
        for u in range(n):
            outgoing[u] = packed._offsets[u + 1] - packed._offsets[u]
        for v in packed._destinations:
            incoming[v] += 1
    elif G == AdjacencyListGraph:
        ref lists = rebind[AdjacencyListGraph](graph)
        for u in range(n):
            var row = lists.neighbors(u)
            outgoing[u] = len(row)
            for v in row:
                incoming[v] += 1
    else:
        var used = 0
        for u in range(n):
            var count = graph.out_degree(u)
            if count < 0 or count > _MAX_EDGES - used:
                raise Error("invalid degree centrality edge count")
            used += count
            outgoing[u] = count
            for i in range(count):
                var v = graph.neighbor_at(u, i)
                if v < 0 or v >= n:
                    raise Error("degree centrality endpoint out of range")
                incoming[v] += 1
    return DegreeCentrality(incoming^, outgoing^)


def degree_centrality(graph: FilteredGraph[_, _]) raises -> DegreeCentrality:
    """Count selected arcs while borrowing a CSR mask and graph unchanged.

    Preserve original vertex IDs, including isolates. O(1+V+E) time
    for E unfiltered arcs, O(1+V) storage. Empty gives empty lists.
    """
    var n = graph.vertex_count()
    var incoming = List[Int](length=n, fill=0)
    var outgoing = List[Int](length=n, fill=0)
    for u in range(n):
        for arc in graph.edges(u):
            incoming[arc.destination] += 1
            outgoing[u] += 1
    return DegreeCentrality(incoming^, outgoing^)
