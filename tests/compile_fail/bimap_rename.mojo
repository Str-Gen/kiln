"""A replacement ends prior borrows."""

from datastructures import BiMap


def main() raises:
    var b = BiMap[String, Int]()
    _ = b.insert("old", 1)
    ref name = b.left_for(1)
    _ = b.replace_left("old", "new")
    print(name)
