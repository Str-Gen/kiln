"""Checked point edits and rectangle sums. See docs/blue1/fenwick_2d.md."""

from std.sys import size_of

comptime _GridSum = SIMD[DType.int128, 1]


def _grid_value(value: _GridSum) raises -> Int64:
    if value < _GridSum(Int64.min) or value > _GridSum(Int64.max):
        raise Error("grid value or sum outside Int64")
    return Int64(value)


def _check_region(
    rows: Int, columns: Int, top: Int, left: Int, bottom: Int, right: Int
) raises:
    if (
        top < 0
        or left < 0
        or top > bottom
        or left > right
        or bottom > rows
        or right > columns
    ):
        raise Error("invalid grid rectangle")


def _grid_size(rows: Int, columns: Int) raises -> Int:
    if rows < 0 or columns < 0:
        raise Error("negative grid dimension")
    if rows and columns > Int.max // size_of[_GridSum]() // rows:
        raise Error("grid storage exceeds size limit")
    return rows * columns


struct Fenwick2D(Copyable, Movable):
    """Own fixed dimensions and exact block sums over Int64 cells.

    Copy independently in O(1+rows*columns) time and space. Empty axes
    are valid. Invalid calls and arithmetic errors leave the grid intact.
    Edits and queries cost O((1+log(rows+1))*(1+log(columns+1))) at most.
    """

    var _rows: Int
    var _columns: Int
    var _cells: List[Int64]
    var _tree: List[_GridSum]

    def __init__(out self, rows: Int, columns: Int) raises:
        """Create zeros in O(1+rows*columns). Reject invalid storage sizes."""
        var n = _grid_size(rows, columns)
        self._rows = rows
        self._columns = columns
        self._cells = List[Int64](length=n, fill=0)
        self._tree = List[_GridSum](length=n, fill=0)

    def __init__(out self, rows: Int, columns: Int, values: List[Int64]) raises:
        """Copy exactly rows*columns row-major values in O(1+rows*columns).

        Require nonnegative dimensions and representable buffer sizes.
        """
        var n = _grid_size(rows, columns)
        if len(values) != n:
            raise Error("incorrect grid length")
        self._rows = rows
        self._columns = columns
        self._cells = List[Int64](capacity=n)
        self._cells.extend(Span(values))
        self._tree = List[_GridSum](
            length=n, fill_with=lambda i: _GridSum(values[i])
        )
        if not n:
            return
        # First form disjoint ascending subblocks along each row.
        # Then combine those row partials along the other dimension.
        for r in range(rows):
            var offset = r * columns
            for c in range(columns):
                var p = c | (c + 1)
                if p < columns:
                    self._tree[offset + p] += self._tree[offset + c]
        for r in range(rows):
            var p = r | (r + 1)
            if p < rows:
                for c in range(columns):
                    self._tree[p * columns + c] += self._tree[r * columns + c]

    def shape(self) -> Tuple[Int, Int]:
        """Return (rows,columns), including zero dimensions, in O(1)."""
        return self._rows, self._columns

    def _index(self, r: Int, c: Int) raises -> Int:
        if r < 0 or r >= self._rows or c < 0 or c >= self._columns:
            raise Error("invalid grid cell")
        return r * self._columns + c

    def get(self, r: Int, c: Int) raises -> Int64:
        """Read a valid zero-based cell in O(1). Reject invalid coordinates."""
        return self._cells[self._index(r, c)]

    def _write(mut self, r: Int, c: Int, i: Int, value: Int64):
        var delta = _GridSum(value) - _GridSum(self._cells[i])
        self._cells[i] = value
        var row = r
        while row < self._rows:
            var col = c
            while col < self._columns:
                self._tree[row * self._columns + col] += delta
                col |= col + 1
            row |= row + 1

    def add(mut self, r: Int, c: Int, delta: Int64) raises:
        """Add at a valid cell. Check the resulting value before mutation."""
        var i = self._index(r, c)
        var value = _grid_value(_GridSum(self._cells[i]) + _GridSum(delta))
        self._write(r, c, i, value)

    def set(mut self, r: Int, c: Int, value: Int64) raises:
        """Replace one valid cell. Even the full Int64 span is supported."""
        var i = self._index(r, c)
        self._write(r, c, i, value)

    def _prefix(self, r: Int, c: Int) -> _GridSum:
        var total = _GridSum(0)
        var row = r
        while row:
            var col = c
            while col:
                total += self._tree[(row - 1) * self._columns + col - 1]
                col &= col - 1
            row &= row - 1
        return total

    def prefix_sum(self, r: Int, c: Int) raises -> Int64:
        """Sum [0,r) x [0,c). Validate endpoints and Int64 result. Empty gives zero.
        """
        _check_region(self._rows, self._columns, 0, 0, r, c)
        if not r or not c:
            return 0
        return _grid_value(self._prefix(r, c))

    def rectangle_sum(
        self, top: Int, left: Int, bottom: Int, right: Int
    ) raises -> Int64:
        """Sum [top,bottom) x [left,right) with ordered in-bounds endpoints.

        Empty rectangles give zero. Reject a result outside Int64.
        """
        _check_region(self._rows, self._columns, top, left, bottom, right)
        if top == bottom or left == right:
            return 0
        return _grid_value(
            (self._prefix(bottom, right) - self._prefix(top, right))
            - (self._prefix(bottom, left) - self._prefix(top, left))
        )
