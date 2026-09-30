"""Repeated accesses adapt an ordered set's shape without changing its keys."""

from datastructures import SplayTree


def main() raises:
    var keys = SplayTree[String]()
    for key in ["apple", "pear", "plum", "banana"]:
        _ = keys.insert(key.copy())
    for query in ["pear", "pear", "missing", "apple"]:
        print(query, keys.contains(query))
    print("Minimum:", keys.minimum())
    print("Maximum:", keys.maximum())
    _ = keys.remove("banana")
    print("Sorted snapshot:", keys.to_list())
