"""Shared row traversal and edge numbering for graph writers."""
from .graph import DirectedGraph
from .simple_undirected_graph import SimpleUndirectedGraph


@fieldwise_init
struct GraphOutputEdge(ImplicitlyCopyable):
    """Detached endpoints and dense output ID, all zero-based.

    O(1) copy. Edge IDs follow source then row order, including each
    parallel arc, or just the lower-source occurrence for simple pairs.
    Recompute the association after edits that change that order.
    """

    var source: Int
    var target: Int
    var edge_id: Int


def _vertex_count[
    G: AnyType
](graph: G) -> Int where (
    conforms_to(G, DirectedGraph) or G == SimpleUndirectedGraph
):
    comptime if conforms_to(G, DirectedGraph):
        return graph.vertex_count()
    else:
        return rebind[SimpleUndirectedGraph](graph).vertex_count()


def _visit_edges[
    G: AnyType
](graph: G, visit: Some[def(GraphOutputEdge) raises]) raises where (
    conforms_to(G, DirectedGraph) or G == SimpleUndirectedGraph
):
    var edge_id = 0

    def emit(u: Int, v: Int) raises {visit, mut edge_id}:
        if edge_id == Int.max:
            raise Error("unrepresentable graph edge count")
        visit(GraphOutputEdge(u, v, edge_id))
        edge_id += 1

    comptime if conforms_to(G, DirectedGraph):
        for u in range(graph.vertex_count()):
            for i in range(graph.out_degree(u)):
                emit(u, graph.neighbor_at(u, i))
    else:
        ref simple = rebind[SimpleUndirectedGraph](graph)
        for u in range(simple.vertex_count()):
            for v in simple.neighbors(u):
                if u < v:
                    emit(u, v)
