"""Bitset Warshall. See docs/blue1/transitive_closure.md."""
from .graph import DirectedGraph
from .dynamic_bitset import DynamicBitSet


def transitive_closure[
    G: DirectedGraph
](graph: G, reflexive: Bool = False) raises -> List[DynamicBitSet]:
    var n = graph.vertex_count()
    var rows = List[DynamicBitSet](capacity=n)
    for i in range(n):
        var row = DynamicBitSet(n)
        if reflexive:
            row.set(i)
        for j in range(graph.out_degree(i)):
            row.set(graph.neighbor_at(i, j))
        rows.append(row^)
    for k in range(n):
        for i in range(n):
            if i != k and rows[i].test(k):
                var merged = rows[i] | rows[k]
                rows[i] = merged^
    return rows^
