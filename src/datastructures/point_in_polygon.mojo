"""Exact winding queries. See docs/blue1/point_in_polygon.md."""
from .convex_hull import IntPoint, _turn


enum PointLocation(Equatable, ImplicitlyCopyable, Writable):
    case outside
    case boundary
    case inside

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


def point_in_polygon(
    point: IntPoint, rings: List[List[IntPoint]]
) raises -> PointLocation:
    point._check()
    var inside = False
    var edge = False
    for ring in rings:
        if len(ring) < 3:
            raise Error("short polygon ring")
        var winding = 0
        var a = ring[len(ring) - 1].copy()
        a._check()
        for b in ring:
            b._check()
            var t = _turn(a, b, point)
            if (
                t == 0
                and min(a.x, b.x) <= point.x <= max(a.x, b.x)
                and min(a.y, b.y) <= point.y <= max(a.y, b.y)
            ):
                edge = True
            if a.y <= point.y < b.y and t > 0:
                winding += 1
            if b.y <= point.y < a.y and t < 0:
                winding -= 1
            a = b.copy()
        if winding != 0:
            inside = not inside
    if edge:
        return .boundary
    if inside:
        return .inside
    return .outside
