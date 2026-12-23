"""A reverse lookup cannot edit an indexed name."""

from datastructures import BiMap


def main() raises:
    var b = BiMap[String, Int]()
    _ = b.insert("old", 1)
    ref name = b.left_for(1)
    name = "new"
