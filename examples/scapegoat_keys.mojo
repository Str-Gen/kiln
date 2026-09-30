"""Ordered insertion with occasional subtree rebuilding and read-only lookup."""

from datastructures import ScapegoatTree


def main() raises:
    var keys = ScapegoatTree[Int]()
    for key in range(100):
        _ = keys.insert(key)
    print("Contains 42:", 42 in keys)
    print("Range:", keys.minimum(), keys.maximum())
    for key in range(90):
        _ = keys.remove(key)
    print("Remaining:", keys.to_list())
