"""Owning ordered keys with AVL balance and nonmutating bounds."""
from datastructures import AVLTree


def main() raises:
    var tree = AVLTree[Int]()
    for key in [30, 10, 20, 50, 40]:
        _ = tree.insert(key)
    print("new duplicate:", tree.insert(20))
    print("first key >= 25:", tree.lower_bound(25).value())
    print("first key > 30:", tree.upper_bound(30).value())
    _ = tree.remove(30)
    for key in tree.to_list():
        print(key)
