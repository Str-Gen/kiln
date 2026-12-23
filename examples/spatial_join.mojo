"""Report pairs of objects that touch or overlap."""
from datastructures import Box, RTree, intersection_join, self_intersection_join


def main() raises:
    var scene = RTree[String, 2]()
    _ = scene.insert(Box[2]([0, 0], [2, 2]), "tile")
    _ = scene.insert(Box[2]([2, 0], [4, 2]), "tile")
    _ = scene.insert(Box[2]([6, 0], [8, 2]), "tile")

    def report(left: Int, right: Int) -> Bool:
        print(left, right)
        return True

    _ = self_intersection_join(scene, report)
    var selection = RTree[Int, 2, 4]()
    _ = selection.insert(Box[2]([1, 1], [3, 1]), 0)
    _ = intersection_join(scene, selection, report)
