"""Count shared floor area or keep the overlap for later clipping."""

from datastructures import IntRect, OrthogonalPolygonSet


def main() raises:
    var a: List[IntRect] = [IntRect(0, 0, 8, 2), IntRect(0, 2, 2, 8)]
    var b: List[IntRect] = [IntRect(1, 1, 7, 5)]
    var hall = OrthogonalPolygonSet.from_rectangles(a)
    var zone = OrthogonalPolygonSet.from_rectangles(b)
    print("shared area", hall.intersection_area(zone))
    if hall.intersects(zone):
        var shared = hall.intersection(zone)
        print("shared perimeter", shared.perimeter())
