"""Erasure and position reuse invalidate a right partner."""

from datastructures import BiMap


def main() raises:
    var b = BiMap[String, Int]()
    _ = b.insert("old", 1)
    ref value = b.right_for("old")
    _ = b.remove_right(1)
    _ = b.insert("again", 2)
    print(value)
