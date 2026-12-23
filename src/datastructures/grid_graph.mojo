"""Implicit wrapped rectangular grid. See docs/blue1/grid_graph.md."""

from .graph import DirectedGraph, _MAX_VERTICES


def _degree(x: Int, n: Int, wrap: Bool) -> Int:
    if n <= 1:
        return 0
    if n == 2:
        return 1
    return 2 if wrap else Int(x > 0) + Int(x + 1 < n)


def _neighbor(x: Int, n: Int, wrap: Bool, index: Int) -> Int:
    # Called only for a valid neighbor. Negative direction first.
    if not index:
        if x:
            return x - 1
        if wrap:
            return n - 1
    return 0 if x + 1 == n else x + 1


struct GridGraph(Copyable, DirectedGraph, Movable):
    """Row-major 2D grid. Own four scalars. All operations O(1).

    Visit row changes before column changes, negative then positive.
    Remove self neighbors and duplicates even on wrapped short axes.
    """

    var _rows: Int
    var _cols: Int
    var _wrap_rows: Bool
    var _wrap_cols: Bool

    def __init__(
        out self,
        rows: Int,
        columns: Int,
        wrap_rows: Bool = False,
        wrap_columns: Bool = False,
    ) raises:
        """Permit zero dimensions. Reject negatives or products above the graph limit.
        """
        if (
            rows < 0
            or columns < 0
            or (rows and columns > _MAX_VERTICES // rows)
        ):
            raise Error("invalid grid dimensions")
        self._rows = rows
        self._cols = columns
        self._wrap_rows = wrap_rows
        self._wrap_cols = wrap_columns

    def vertex_count(self) -> Int:
        """Number of cells. Zero if either dimension is zero."""
        return self._rows * self._cols

    def vertex(self, row: Int, column: Int) raises -> Int:
        """Get a dense ID for in-range coordinates. No wrapping of input IDs."""
        if row < 0 or row >= self._rows or column < 0 or column >= self._cols:
            raise Error("grid coordinate out of range")
        return row * self._cols + column

    def coordinates(self, vertex: Int) raises -> Tuple[Int, Int]:
        """Get (row,column) for a valid dense ID. Invalid IDs raise."""
        if vertex < 0 or vertex >= self.vertex_count():
            raise Error("grid vertex out of range")
        return vertex // self._cols, vertex % self._cols

    def out_degree(self, vertex: Int) raises -> Int:
        """Count distinct nonself neighbors, at most four. Invalid ID raises."""
        var r, c = self.coordinates(vertex)
        return _degree(r, self._rows, self._wrap_rows) + _degree(
            c, self._cols, self._wrap_cols
        )

    def neighbor_at(self, vertex: Int, index: Int) raises -> Int:
        """Read a neighbor by zero-based row index. Reject invalid vertex or index.
        """
        var r, c = self.coordinates(vertex)
        var a = _degree(r, self._rows, self._wrap_rows)
        if index < 0 or index >= a + _degree(c, self._cols, self._wrap_cols):
            raise Error("grid neighbor out of range")
        if index < a:
            r = _neighbor(r, self._rows, self._wrap_rows, index)
        else:
            c = _neighbor(c, self._cols, self._wrap_cols, index - a)
        return r * self._cols + c
