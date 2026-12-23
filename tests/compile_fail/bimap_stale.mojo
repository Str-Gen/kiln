"""Inserting another pair can grow both directories."""

from datastructures import BiMap


def main() raises:
    var b = BiMap[String, Int]()
    _ = b.insert("old", 1)
    ref name = b.left_for(1)
    for i in range(2, 18):
        _ = b.insert(String(i), i)
    print(name)
