"""Declared sparse grid. See docs/blue1/sparse_fenwick_2d.md."""

from std.sys import size_of
from .fenwick_2d import _GridSum, _grid_value, _check_region
from .flat_set import _flat_bound
from ._compressed_fenwick import (
    _CompressedFenwick,
    _coordinate_rank,
    _unique_coordinates,
)

comptime _Site = Tuple[Int, Int]


def _before(a: _Site, b: _Site) -> Bool:
    return a[1] < b[1] or (a[1] == b[1] and a[0] < b[0])


def _distinct(
    universe: List[_Site], rows: Int, columns: Int
) raises -> List[_Site]:
    if rows < 0 or columns < 0:
        raise Error("negative grid dimension")
    if len(universe) > Int.max // size_of[_Site]():
        raise Error("sparse grid declarations exceed storage")
    var points = List[_Site](capacity=len(universe))
    for site in universe:
        if site[0] < 0 or site[0] >= rows or site[1] < 0 or site[1] >= columns:
            raise Error("invalid sparse grid declaration")
        points.append(site.copy())
    sort[stable=True](points, _before)
    var k = 0
    for i in range(len(points)):
        if k == 0 or points[i] != points[k - 1]:
            points[k] = points[i]
            k += 1
    if k == len(points):
        return points^
    var live = List[_Site](capacity=k)
    live.extend(points[:k])
    return live^


def _buckets(
    points: List[_Site], rows: List[Int]
) raises -> List[_CompressedFenwick]:
    var n = len(rows)
    if n > Int.max // size_of[_CompressedFenwick]():
        raise Error("sparse grid rows exceed storage")
    var columns = List[List[Int]](length=n, fill=List[Int]())
    # Column-major iteration produces nondecreasing subsequences in
    # every ancestor. Collapse equal columns as they arrive.
    for r, c in points:
        var i = _coordinate_rank(rows, r)
        while i < n:
            var size = len(columns[i])
            if not size or columns[i][size - 1] != c:
                columns[i].append(c)
            i |= i + 1
    var blocks = List[_CompressedFenwick](capacity=n)
    for i in range(n):
        var keys = List[Int]()
        swap(keys, columns[i])
        blocks.append(_CompressedFenwick(increasing=keys^))
    return blocks^


struct SparseFenwick2D(Copyable, Movable):
    """Own declared Int64 cells with sparse wide Fenwick blocks.

    For u distinct declarations use O(1+u log(u+1)) space and copy
    time. Edits and sums take O(1+log²(u+1)) worst-case time. Invalid
    calls and overflow leave the grid intact. No internal views escape.
    """

    var _rows: Int
    var _columns: Int
    var _sites: List[_Site]
    var _values: List[Int64]
    var _row_keys: List[Int]
    var _blocks: List[_CompressedFenwick]

    def __init__(
        out self, rows: Int, columns: Int, universe: List[_Site]
    ) raises:
        """Borrow k sites and build zeros in O(1+k log(k+1)) worst-case time.

        Require nonnegative dimensions and in-bounds sites. Repeats and
        empty inputs are valid. Reject unrepresentable buffers.
        """
        var points = _distinct(universe, rows, columns)
        var row_keys = _unique_coordinates(
            List[Int](length=len(points), fill_with=lambda i: points[i][0])
        )
        var blocks = _buckets(points, row_keys)
        self._rows = rows
        self._columns = columns
        self._values = List[Int64](length=len(points), fill=0)
        self._sites = points^
        self._row_keys = row_keys^
        self._blocks = blocks^

    def shape(self) -> Tuple[Int, Int]:
        """Return (rows,columns), preserving empty axes, in O(1)."""
        return self._rows, self._columns

    def point_count(self) -> Int:
        """Return the number of unique sites including zeros in O(1)."""
        return len(self._sites)

    def _index(self, r: Int, c: Int) raises -> Int:
        if r < 0 or r >= self._rows or c < 0 or c >= self._columns:
            raise Error("invalid sparse grid cell")
        var i = _flat_bound[_before](self._sites, (r, c))
        if i < len(self._sites) and self._sites[i] == (r, c):
            return i
        return -1

    def declared(self, r: Int, c: Int) raises -> Bool:
        """Check a valid position in O(1+log(u+1)). Raise on invalid coordinates.
        """
        return self._index(r, c) >= 0

    def get(self, r: Int, c: Int) raises -> Int64:
        """Read a valid cell in O(1+log(u+1)). Undeclared cells give zero."""
        var i = self._index(r, c)
        return self._values[i] if i >= 0 else Int64(0)

    def _edit[adding: Bool](mut self, r: Int, c: Int, value: Int64) raises:
        var i = self._index(r, c)
        if i < 0:
            raise Error("undeclared sparse grid cell")
        var old = _GridSum(self._values[i])
        var next: Int64
        comptime if adding:
            next = _grid_value(old + _GridSum(value))
        else:
            next = value
        var delta = _GridSum(next) - old
        self._values[i] = next
        var row = _coordinate_rank(self._row_keys, r)
        while row < len(self._blocks):
            self._blocks[row].add(c, delta)
            row |= row + 1

    def add(mut self, r: Int, c: Int, delta: Int64) raises:
        """Add to a declared cell after checking the new value fits Int64."""
        self._edit[True](r, c, delta)

    def set(mut self, r: Int, c: Int, value: Int64) raises:
        """Replace one declared cell. Invalid or undeclared sites raise."""
        self._edit[False](r, c, value)

    def _prefix(self, r: Int, c: Int) -> _GridSum:
        var end = _coordinate_rank(self._row_keys, r)
        var total = _GridSum(0)
        while end:
            total += self._blocks[end - 1].before(c)
            end &= end - 1
        return total

    def prefix_sum(self, r: Int, c: Int) raises -> Int64:
        """Sum [0,r) x [0,c). Validate endpoints and Int64 result. Empty gives zero.
        """
        _check_region(self._rows, self._columns, 0, 0, r, c)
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
