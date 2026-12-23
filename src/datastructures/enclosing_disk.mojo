"""Bounded integer smallest enclosing disk. See docs/blue1/enclosing_disk.md."""

from std.math import isfinite, sqrt
from .convex_hull import IntPoint, _turn

comptime _W = SIMD[DType.int128, 1]


@fieldwise_init
struct EnclosingDisk(Copyable, Movable):
    """Rounded center and radius, and one to three original support IDs."""

    var center_x: Float64
    var center_y: Float64
    var radius: Float64
    var support: List[Int]

    def contains(
        self, p: IntPoint, tolerance: Float64 = 0.000004
    ) raises -> Bool:
        """Test closed membership with absolute radial slack in O(1).

        Require coordinates in ±10⁹ and a finite nonnegative tolerance.
        """
        p._check()
        if tolerance < 0 or not isfinite(tolerance):
            raise Error("invalid radial tolerance")
        var x = Float64(p.x) - self.center_x
        var y = Float64(p.y) - self.center_y
        return sqrt(x * x + y * y) - self.radius <= tolerance


def _dot(o: IntPoint, p: IntPoint, q: IntPoint) -> Int:
    return (p.x - o.x) * (q.x - o.x) + (p.y - o.y) * (q.y - o.y)


@fieldwise_init
struct _Disk(ImplicitlyCopyable):
    var a: Int
    var b: Int
    var c: Int

    def sign(self, p: List[IntPoint], i: Int) -> _W:
        # Positive outside. Store triples in counterclockwise order.
        if self.a < 0:
            return 1
        ref a = p[self.a]
        ref x = p[i]
        if self.b < 0:
            return _W(_dot(a, x, x))
        ref b = p[self.b]
        if self.c < 0:
            return _W(_dot(x, a, b))
        ref c = p[self.c]
        return (
            _W(_dot(a, x, x)) * _W(_turn(a, b, c))
            - _W(_dot(a, b, b)) * _W(_turn(a, x, c))
            - _W(_dot(a, c, c)) * _W(_turn(a, b, x))
        )

    def offset(self, p: List[IntPoint]) -> Tuple[_W, _W, _W]:
        # Return the center relative to a with a common denominator.
        if self.b < 0:
            return _W(0), _W(0), _W(1)
        ref a = p[self.a]
        ref b = p[self.b]
        var x = _W(b.x - a.x)
        var y = _W(b.y - a.y)
        if self.c < 0:
            return x, y, _W(2)
        ref c = p[self.c]
        var h = _W(_dot(a, b, b))
        var q = _W(_dot(a, c, c))
        return (
            h * _W(c.y - a.y) - q * y,
            q * x - h * _W(c.x - a.x),
            2 * _W(_turn(a, b, c)),
        )

    def support(self, p: List[IntPoint], x: _W, y: _W) raises -> List[Int]:
        if self.b < 0:
            return [self.a]
        if self.c < 0:
            return [self.a, self.b]
        # With cocircular points the last defining triple can be obtuse.
        # Bracket the antipode of a by the nearest boundary directions.
        ref a = p[self.a]
        var left = -1
        var right = -1
        for i in range(len(p)):
            if self.sign(p, i) != 0:
                continue
            ref b = p[i]
            if a.x == b.x and a.y == b.y:
                continue
            var cross = _W(b.x - a.x) * y - _W(b.y - a.y) * x
            if cross == 0:
                return [self.a, i]
            if cross > 0:
                if left < 0 or _turn(a, p[left], b) > 0:
                    left = i
            elif right < 0 or _turn(a, p[right], b) < 0:
                right = i
        if left < 0 or right < 0 or _dot(a, p[left], p[right]) < 0:
            raise Error("invalid disk support")
        if _dot(a, p[left], p[right]) == 0:
            return [left, right]
        return [self.a, left, right]


def enclosing_disk(points: List[IntPoint]) raises -> Optional[EnclosingDisk]:
    """Smallest closed disk for points in ±10⁹. None for empty input.

    Validate every point, borrow the list and own the result. Deterministic
    shuffled incremental construction. Exact support decisions, rounded
    Float64 output. Worst O(1+n³) time and O(1+n) extra storage.
    """
    var n = len(points)
    if not n:
        return None
    var order = List[Int](capacity=n)
    var s = UInt64(12401)
    for i in range(n):
        points[i]._check()
        order.append(i)
        s = s * 6364136223846793005 + 1442695040888963407
        var j = Int(s % UInt64(i + 1))
        order[i] = order[j]
        order[j] = i
    var disk = _Disk(-1, -1, -1)
    for i in range(n):
        var a = order[i]
        if disk.sign(points, a) <= 0:
            continue
        disk = _Disk(a, -1, -1)
        for j in range(i):
            var b = order[j]
            if disk.sign(points, b) <= 0:
                continue
            disk = _Disk(a, b, -1)
            for k in range(j):
                var c = order[k]
                if disk.sign(points, c) > 0:
                    var turn = _turn(points[a], points[b], points[c])
                    if not turn:
                        raise Error("infeasible collinear disk constraints")
                    disk = _Disk(a, b, c) if turn > 0 else _Disk(a, c, b)
    var x, y, den = disk.offset(points)
    ref base = points[disk.a]
    var dx = Float64(x) / Float64(den)
    var dy = Float64(y) / Float64(den)
    var cx = Float64(x + _W(base.x) * den) / Float64(den)
    var cy = Float64(y + _W(base.y) * den) / Float64(den)
    return EnclosingDisk(
        cx, cy, sqrt(dx * dx + dy * dy), disk.support(points, x, y)
    )
