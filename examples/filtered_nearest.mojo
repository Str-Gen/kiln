"""Rank only records touching the selection rectangle."""
from datastructures import Box, RTree
from datastructures.ball_tree import Point


def main() raises:
    var tree = RTree[String, 2]()
    _ = tree.insert(Box[2]([0, 0], [1, 1]), "outside")
    _ = tree.insert(Box[2]([3, 1], [4, 2]), "dock")
    _ = tree.insert(Box[2]([1, 3], [2, 4]), "station")
    var result = tree.knn_intersecting(
        Point[2]([0, 0]), Box[2]([2, 2], [5, 5]), 2
    )
    for hit in result.records:
        print(hit.id, hit.value)
    print("visited nodes", result.visited_nodes)
