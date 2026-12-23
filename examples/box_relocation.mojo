"""Move two indexed boxes without changing their IDs."""
from datastructures import Box, BoxMove, RTree


def main() raises:
    var tree = RTree[String, 1]()
    var a = tree.insert(Box[1]([0], [1]), "gate")
    var b = tree.insert(Box[1]([3], [5]), "lamp")
    tree.relocate(
        [BoxMove[1](b, Box[1]([7], [8])), BoxMove[1](a, Box[1]([8], [9]))]
    )
    for hit in tree.query(Box[1]([8], [8])):
        print(hit.id, hit.value)
