"""Incoming adjacency rows retaining original edge positions."""

from .graph import CSRGraph, DirectedGraph, _MAX_EDGES


struct GraphTranspose(Copyable, Movable):
    """Own incoming CSR rows and source-major arc positions.

    Copy and storage O(V+E+1). Views expire on move, replacement or
    destruction of this value. See docs/blue1/graph_transpose.md.
    """

    var _graph: CSRGraph
    var _positions: List[Int]

    def __init__[G: DirectedGraph](out self, graph: G) raises:
        """Reverse a borrowed graph, preserving loops, duplicates and isolates.

        Require stable DirectedGraph access. Empty is valid. Invalid sizes
        or endpoints raise. O(V+E+1) worst-case time with O(1) scratch.
        """
        var n = graph.vertex_count()
        var reverse = CSRGraph(n, [])
        var m = 0
        for u in range(n):
            var degree = graph.out_degree(u)
            if degree < 0 or degree > _MAX_EDGES - m:
                raise Error("invalid transpose edge count")
            m += degree
            for j in range(degree):
                var v = graph.neighbor_at(u, j)
                if v < 0 or v >= n:
                    raise Error("transpose endpoint outside graph")
                reverse._offsets[v] += 1
        reverse._row_ends()
        reverse._destinations = List[Int](length=m, fill=0)
        var positions = List[Int](length=m, fill=0)
        # Reverse traversal and descending insertion cursors preserve
        # original arc order within each new row.
        for u in range(n - 1, -1, -1):
            for j in range(graph.out_degree(u) - 1, -1, -1):
                var v = graph.neighbor_at(u, j)
                reverse._offsets[v] -= 1
                var slot = reverse._offsets[v]
                reverse._destinations[slot] = u
                m -= 1
                positions[slot] = m
        self._graph = reverse^
        self._positions = positions^

    def graph(self) -> ref[self._graph] CSRGraph:
        """Borrow the reversed graph in O(1)."""
        return self._graph

    def positions(self) -> type_of(Span(self._positions)):
        """Borrow all original positions in reversed CSR order in O(1)."""
        return Span(self._positions)

    def original_position(self, vertex: Int, index: Int) raises -> Int:
        """Read the original flat position in O(1). Reject invalid row/index."""
        if index < 0 or index >= self._graph.out_degree(vertex):
            raise Error("transpose row index out of bounds")
        return self._positions[self._graph._offsets[vertex] + index]
