"""Closed-box intersection preserves separate records at shared boundaries."""
from datastructures import RTree, Box


def main() raises:
    var tree = RTree[String, 2]()
    var room = Box[2]([0, 0], [4, 3])
    var id = tree.insert(room, "meeting room")
    _ = tree.insert(room, "second record, same geometry")
    var door = Box[2]([4, 1], [4, 2])
    for hit in tree.query(door):
        print(hit.id, hit.value)
    _ = tree.remove(id)
    print("remaining:", len(tree))
