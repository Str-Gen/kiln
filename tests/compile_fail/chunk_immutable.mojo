"""Disjoint positions do not grant writes to immutable backing data."""
from std.collections import ImmSpan
from datastructures import chunks


def main() raises:
    var items: List[Int] = [1, 2, 3]
    var part = chunks(ImmSpan(items), 2)[0]
    part[0] = 4
