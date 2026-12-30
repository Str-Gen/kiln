"""Cut a courtyard out of a floor plan."""

from datastructures import IntRect, OrthogonalPolygonSet


def main() raises:
    var floor: List[IntRect] = [IntRect(0, 0, 12, 8)]
    var court: List[IntRect] = [IntRect(4, 2, 8, 6)]
    var whole = OrthogonalPolygonSet.from_rectangles(floor)
    var opening = OrthogonalPolygonSet.from_rectangles(court)
    if opening.is_subset(whole):
        var room = whole.difference(opening)
        print("floor area", room.area())
        print("wall length", room.perimeter())
