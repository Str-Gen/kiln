"""Exact planar primitives. See docs/blue1/convex_hull.md."""


@fieldwise_init
struct IntPoint(Copyable, Movable):
    var x: Int
    var y: Int

    def _check(self) raises:
        if (
            self.x < -1000000000
            or self.x > 1000000000
            or self.y < -1000000000
            or self.y > 1000000000
        ):
            raise Error("coordinate outside exact range")


def _before(a: IntPoint, b: IntPoint) -> Bool:
    return a.x < b.x or (a.x == b.x and a.y < b.y)


def _turn(a: IntPoint, b: IntPoint, c: IntPoint) -> Int:
    return (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)


def convex_hull(points: List[IntPoint]) raises -> List[IntPoint]:
    for p in points:
        p._check()
    var a = points.copy()
    sort[stable=True](a, _before)
    var n = len(a)
    if n < 2 or not _before(a[0], a[n - 1]):
        if n > 1:
            return [a[0].copy()]
        return a^
    var h = List[IntPoint]()
    for side in range(2):
        var base = len(h)
        for j in range(n):
            var i = j if side == 0 else n - 1 - j
            while (
                len(h) >= base + 2
                and _turn(h[len(h) - 2], h[len(h) - 1], a[i]) <= 0
            ):
                _ = h.pop()
            h.append(a[i].copy())
        _ = h.pop()
    return h^
