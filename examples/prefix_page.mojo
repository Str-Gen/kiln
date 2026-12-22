"""Retrieve a second page after the last returned byte key."""

from datastructures import RadixMap, prefix_page


def main() raises:
    var t = RadixMap[Int]()
    for i in range(6):
        _ = t.insert([1, UInt8(i)], i)
    var first = prefix_page(t, [1], None, 3)
    print(first)
    var after = Optional(first[2].copy())
    _ = t.erase(first[2])
    print(prefix_page(t, [1], after, 3))
