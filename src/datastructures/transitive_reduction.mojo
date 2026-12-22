"""DAG cover edges. See docs/blue1/transitive_reduction.md."""
from .graph import DirectedGraph, AdjacencyListGraph
from .graph_algorithms import topological_order
from .transitive_closure import _check_reachability_size
from .dynamic_bitset import DynamicBitSet


def transitive_reduction[
    G: DirectedGraph
](graph: G) raises -> AdjacencyListGraph:
    _check_reachability_size(graph.vertex_count())
    var order = topological_order(graph)
    var n = len(order)
    var result = AdjacencyListGraph(n)
    var incoming = AdjacencyListGraph(n)
    var ordered = AdjacencyListGraph(n)
    var rows = List[DynamicBitSet](capacity=n)
    for u in range(n):
        rows.append(DynamicBitSet(n))
        for j in range(graph.out_degree(u)):
            incoming.add_edge(graph.neighbor_at(u, j), u)
    # Bucket by destination rank without sorting individual rows.
    for v in order:
        for u in incoming.neighbors(v):
            ordered.add_edge(u, v)
    for i in range(n):
        var u = order[n - i - 1]
        var covered = DynamicBitSet(n)
        covered.set(u)
        for v in ordered.neighbors(u):
            if not covered.test(v):
                result.add_edge(u, v)
                covered = covered | rows[v]
        rows[u] = covered^
    return result^
