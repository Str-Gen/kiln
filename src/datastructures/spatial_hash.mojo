"""Uniform spatial hash for moving planar points. See docs/blue1/spatial_hash.md."""

from .convex_hull import IntPoint

comptime _Cell = Tuple[Int, Int]


def _floor_cell(x: Int, width: Int) -> Int:
    return x // width if x >= 0 else -1 - ((-1 - x) // width)


def _key(p: IntPoint, width: Int) -> _Cell:
    return _floor_cell(p.x, width), _floor_cell(p.y, width)


@fieldwise_init
struct RadiusMatches(Copyable, Movable):
    """Owned matching IDs in unspecified order and exact distance test count."""

    var ids: List[Int]
    var tested: Int

    def _test(mut self, i: Int, p: IntPoint, q: IntPoint, squared: Int):
        self.tested += 1
        var dx = p.x - q.x
        var dy = p.y - q.y
        if dx * dx + dy * dy <= squared:
            self.ids.append(i)


struct SpatialHash(Copyable, Movable, Sized):
    """Own mutable positions by stable input ID, with one chain per cell.

    Independent copies. O(1+n) expected build time and O(1+n) storage.
    Hash collisions can give quadratic build time. No borrowed views.
    """

    var _width: Int
    var _points: List[IntPoint]
    var _prev: List[Int]
    var _next: List[Int]
    var _heads: Dict[_Cell, Int]

    def __init__(out self, points: List[IntPoint], width: Int) raises:
        """Borrow points. Require positive cell width and coordinates in ±10⁹.

        Accept duplicates and empty input. Reject oversized storage.
        """
        var n = len(points)
        if width <= 0 or n > Int.max // 256:
            raise Error("invalid spatial hash dimensions")
        for p in points:
            p._check()
        self._width = width
        self._points = List[IntPoint](capacity=n)
        self._points.extend(Span(points))
        self._prev = List[Int](length=n, fill=-1)
        self._next = List[Int](length=n, fill=-1)
        self._heads = Dict[_Cell, Int]()
        for i in range(n):
            self._link(i, _key(points[i], width))

    def __len__(self) -> Int:
        """Read the fixed number of points in O(1)."""
        return len(self._points)

    def cell_count(self) -> Int:
        """Read the number of nonempty cells in O(1)."""
        return len(self._heads)

    def point(self, id: Int) raises -> IntPoint:
        """Copy current coordinates in O(1). Invalid IDs raise."""
        if id < 0 or id >= len(self):
            raise Error("invalid point ID")
        return self._points[id].copy()

    def _link(mut self, id: Int, key: _Cell):
        var head = self._heads.get(key, -1)
        self._prev[id] = -1
        self._next[id] = head
        if head >= 0:
            self._prev[head] = id
        self._heads[key] = id

    def move_point(mut self, id: Int, p: IntPoint) raises:
        """Copy new coordinates. Validate ID and point before mutation.

        Expected amortized O(1) hash updates. See docs for collision costs.
        """
        p._check()
        var before = _key(self.point(id), self._width)
        var after = _key(p, self._width)
        if before != after:
            var prev = self._prev[id]
            var next = self._next[id]
            if prev >= 0:
                self._next[prev] = next
            elif next >= 0:
                self._heads[before] = next
            else:
                _ = self._heads.pop(before, -1)
            if next >= 0:
                self._prev[next] = prev
            self._link(id, after)
        self._points[id] = p.copy()

    def within(self, q: IntPoint, radius: Int) raises -> RadiusMatches:
        """Find all points within a closed integer radius, including coincident.

        Reject negative radii or invalid coordinates. Empty gives no IDs.
        Expected O(1+min(cells in square,n)+tested) time. O(1+hits) output.
        """
        q._check()
        if radius < 0:
            raise Error("negative query radius")
        var r = min(radius, 3000000000)
        var x0 = _floor_cell(q.x - r, self._width)
        var y0 = _floor_cell(q.y - r, self._width)
        var x1 = _floor_cell(q.x + r, self._width)
        var y1 = _floor_cell(q.y + r, self._width)
        var result = RadiusMatches([], 0)
        # Compare area by division before any product or empty-cell scan.
        if x1 - x0 + 1 > len(self) // (y1 - y0 + 1):
            for i in range(len(self)):
                result._test(i, self._points[i], q, r * r)
        else:
            for x in range(x0, x1 + 1):
                for y in range(y0, y1 + 1):
                    var i = self._heads.get((x, y), -1)
                    while i >= 0:
                        result._test(i, self._points[i], q, r * r)
                        i = self._next[i]
        return result^
