"""Find cells that changed between two versions of a room."""

from datastructures import IntRect, OrthogonalPolygonSet


def main() raises:
    var before: List[IntRect] = [IntRect(0, 0, 6, 3)]
    var after: List[IntRect] = [IntRect(1, 0, 7, 3)]
    var old = OrthogonalPolygonSet.from_rectangles(before)
    var new = OrthogonalPolygonSet.from_rectangles(after)
    print("changed area", old.symmetric_difference_area(new))
    var changed = old.symmetric_difference(new)
    for r in changed.rectangles():
        print(r.left, r.bottom, r.right, r.top)
