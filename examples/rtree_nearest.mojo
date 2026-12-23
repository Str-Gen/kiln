"""Find nearby rectangles after deleting one by stable ID."""

from datastructures import Box, RTree
from datastructures.ball_tree import Point


def main() raises:
    var tree = RTree[String, 2]()
    var old = tree.insert(Box[2]([0, 0], [1, 1]), "closed")
    _ = tree.insert(Box[2]([2, 0], [4, 3]), "library")
    _ = tree.insert(Box[2]([-3, 0], [-2, 1]), "station")
    _ = tree.remove(old)
    var here = Point[2]([1, 1])
    print("closest", tree.nearest(here).value)
    for place in tree.knn(here, 2):
        print(place.id, place.value)
