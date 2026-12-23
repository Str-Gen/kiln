"""Immutable simple adjacency for decomposition and coloring."""

from .undirected_components import UndirectedEdge, _incidence


struct SimpleUndirectedGraph(Copyable, Movable):
    """Own distinct symmetric neighbors in first-occurrence order.

    Independent copies cost O(V+E+1) for E distinct edges. Neighbor
    views expire on move, replacement or destruction of the owner.
    See docs/blue1/core_numbers.md.
    """

    var _rows: List[List[Int]]
    var _edges: Int

    def __init__(out self, n: Int, edges: List[UndirectedEdge]) raises:
        """Borrow M edges in O(V+M+1) time and space. Empty is valid.

        Reject loops, invalid endpoints or unrepresentable graph buffers.
        Parallel and reversed duplicates collapse into one undirected edge.
        """
        for e in edges:
            if e.u == e.v:
                raise Error("self-loop in simple graph")
        var input = _incidence(n, edges)
        var seen = List[Int](length=n, fill=-1)
        var rows = List[List[Int]](capacity=n)
        var count = 0
        for u in range(n):
            var row = List[Int]()
            for i in input[u]:
                var v = edges[i]._other(u)
                if seen[v] != u:
                    seen[v] = u
                    row.append(v)
                    count += Int(u < v)
            rows.append(row^)
        self._rows = rows^
        self._edges = count

    def vertex_count(self) -> Int:
        """Return the number of vertices in O(1), including isolates."""
        return len(self._rows)

    def edge_count(self) -> Int:
        """Return the number of distinct undirected pairs in O(1)."""
        return self._edges

    def degree(self, v: Int) raises -> Int:
        """Return the number of neighbors in O(1). Invalid vertex raises."""
        return len(self.neighbors(v))

    def neighbors(self, v: Int) raises -> type_of(Span(self._rows[0])):
        """Borrow the row in O(1). Invalid vertex raises. Isolates give []."""
        if v < 0 or v >= len(self._rows):
            raise Error("vertex outside simple graph")
        return Span(self._rows[v])
