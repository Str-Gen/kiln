"""Borrowed edge masks for CSR. See docs/blue1/filtered_graph.md."""

from std.iter import StopIteration
from .graph import CSRGraph, AdjacencyListGraph


@fieldwise_init
struct FilteredArc(ImplicitlyCopyable):
    """Original flat CSR position and destination, detached in O(1)."""

    var edge_id: Int
    var destination: Int


@fieldwise_init
struct _Edges[g: ImmOrigin, m: ImmOrigin](Copyable, Movable):
    var _graph: Pointer[CSRGraph, Self.g]
    var _mask: ImmSpan[Bool, Self.m]
    var _pos: Int
    var _end: Int

    def __iter__(self) -> Self:
        return self.copy()

    def __next__(mut self) raises StopIteration -> FilteredArc:
        while self._pos < self._end:
            var i = self._pos
            self._pos += 1
            if self._mask[i]:
                return FilteredArc(i, self._graph[]._destinations[i])
        raise StopIteration()


struct FilteredGraph[g: ImmOrigin, m: ImmOrigin](Copyable, Movable):
    """Borrow original CSR and mask. All vertex and arc IDs stay fixed.

    View and row copies take O(1). Finish all borrows before moving,
    changing or destroying either owner. No selected rows are cached.
    """

    var _graph: Pointer[CSRGraph, Self.g]
    var _mask: ImmSpan[Bool, Self.m]

    def __init__(
        out self, graph: Pointer[CSRGraph, Self.g], mask: ImmSpan[Bool, Self.m]
    ) raises:
        """Borrow one Boolean per CSR position. O(1). Length mismatch raises."""
        if len(mask) != graph[].edge_count():
            raise Error("wrong CSR edge mask length")
        self._graph = graph
        self._mask = mask

    def vertex_count(self) -> Int:
        """Original vertex count in O(1), including isolates."""
        return self._graph[].vertex_count()

    def edge_count(self) -> Int:
        """Count selected arcs in O(1+E) time and constant space."""
        var count = 0
        for bit in self._mask:
            count += Int(bit)
        return count

    def edges(self, u: Int) raises -> _Edges[Self.g, Self.m]:
        """Borrow a row in O(1), rejecting invalid IDs.

        Stable order, O(1+original degree) for full iteration even
        with no matches. A single next can scan the entire row.
        """
        if u < 0 or u >= self.vertex_count():
            raise Error("invalid filtered vertex")
        ref offsets = self._graph[]._offsets
        return _Edges[Self.g, Self.m](
            self._graph, self._mask, offsets[u], offsets[u + 1]
        )

    def out_degree(self, u: Int) raises -> Int:
        """Count accepted arcs in O(1+original degree). Invalid ID raises."""
        var n = 0
        for _ in self.edges(u):
            n += 1
        return n

    def materialize(self) raises -> CSRGraph:
        """Own a new CSR with compacted arc positions and original vertex IDs.

        O(1+V+E) time and O(1+V+selected) storage, including empty.
        """
        var out_graph = AdjacencyListGraph(self.vertex_count())
        for u in range(self.vertex_count()):
            for edge in self.edges(u):
                out_graph.add_edge(u, edge.destination)
        return out_graph.to_csr()


def filtered_graph(
    graph: CSRGraph, mask: List[Bool]
) raises -> FilteredGraph[origin_of(graph), origin_of(mask[0])]:
    """Borrow graph and mask in O(1). Require one bit per CSR arc.

    True retains the edge. An empty graph takes an empty mask.
    """
    return FilteredGraph[origin_of(graph), origin_of(mask[0])](
        Pointer(to=graph), Span(mask)
    )
