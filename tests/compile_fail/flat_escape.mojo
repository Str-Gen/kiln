"""Resizing an inner list invalidates a flattened element borrow."""
from std.collections import ImmSpan
from datastructures import flatten


def main() raises:
    var rows: List[List[Int]] = [[1, 2], [3]]
    var view = flatten(ImmSpan(rows))
    ref item = view[1]
    rows[0].append(4)
    print(item)
