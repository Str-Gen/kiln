"""Join an aisle to a rectangular room with a courtyard."""

from datastructures import IntPoint, IntRect, OrthogonalPolygonSet


def main() raises:
    var room: List[List[IntPoint]] = [
        [IntPoint(0, 0), IntPoint(8, 0), IntPoint(8, 6), IntPoint(0, 6)],
        [IntPoint(2, 2), IntPoint(6, 2), IntPoint(6, 4), IntPoint(2, 4)],
    ]
    var aisle: List[IntRect] = [IntRect(7, 1, 12, 3)]
    var floor = OrthogonalPolygonSet(room).union(
        OrthogonalPolygonSet.from_rectangles(aisle)
    )
    print("area", floor.area(), "perimeter", floor.perimeter())
    print("courtyard", floor.locate(IntPoint(4, 3)))
    for r in floor.rectangles():
        print(r.left, r.bottom, r.right, r.top)
