"""Reachability rows by components. See docs/blue1/transitive_closure.md."""
from std.sys import size_of
from .graph import AdjacencyListGraph, DirectedGraph
from .dynamic_bitset import DynamicBitSet
from .strongly_connected_components import strongly_connected_components


def _check_reachability_size(n: Int) raises:
    # Check the directory and all backing words before the first allocation.
    # Division avoids forming n * ceil(n/64) in the caller's integer type.
    if n < 0:
        raise Error("negative vertex count")
    var words = n // 64 + Int(n % 64 != 0)
    var row_bytes = size_of[DynamicBitSet]() + words * size_of[UInt64]()
    if n > Int.max // row_bytes:
        raise Error("reachability matrix too large")


def transitive_closure[
    G: DirectedGraph
](graph: G, reflexive: Bool = False) raises -> List[DynamicBitSet]:
    """Return row i with bit j set for each walk from i to j.

    Walks have positive length unless reflexive. Borrow the graph, loops and
    repeated arcs included. For W = ceil(V/64) and D distinct arcs between
    components take O(1+E+(V+D)W) worst-case time and O(1+E+VW) space. Raise
    if the rows cannot be represented. Graph errors propagate.
    """
    var n = graph.vertex_count()
    _check_reachability_size(n)
    var parts = strongly_connected_components(graph)
    var count = len(parts.components)
    # Component IDs are a topological order. Bucket by destination to list
    # the nearest successors first, so later ones are often covered already.
    var incoming = AdjacencyListGraph(count)
    for c in range(count):
        for d in parts.condensation.neighbors(c):
            incoming.add_edge(d, c)
    var successors = AdjacencyListGraph(count)
    for d in range(count):
        for c in incoming.neighbors(d):
            successors.add_edge(c, d)

    var rows = List[DynamicBitSet](length=n, fill=DynamicBitSet())
    for c in range(count - 1, -1, -1):
        ref members = parts.components[c]
        var row = DynamicBitSet(n)
        for d in successors.neighbors(c):
            # A covered successor brought its whole row with it.
            var v = parts.components[d][0]
            if row.test(v):
                continue
            for w in parts.components[d]:
                row.set(w)
            ref reached = rows[v]
            for i in range(len(row._words)):
                row._words[i] |= reached._words[i]
        var root = members[0]
        var cyclic = reflexive or len(members) > 1
        if not cyclic:
            for j in range(graph.out_degree(root)):
                if graph.neighbor_at(root, j) == root:
                    cyclic = True
                    break
        if cyclic:
            for v in members:
                row.set(v)
        for i in range(1, len(members)):
            rows[members[i]] = row.copy()
        rows[root] = row^
    return rows^
