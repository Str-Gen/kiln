"""Pair copies still depend on the borrowed list."""
from std.collections import ImmSpan
from datastructures import adjacent_pairs


def main() raises:
    var items: List[Int] = [1, 2, 3]
    var row = adjacent_pairs(ImmSpan(items))[1].copy()
    items.clear()
    print(row.second())
