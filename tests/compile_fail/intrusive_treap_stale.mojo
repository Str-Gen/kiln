"""A copied interval cursor cannot survive a structural edit."""

from datastructures import TreapNode, IntrusiveTreap


def main() raises:
    var rows = [TreapNode(7, 1, 42), TreapNode(7, 1, 12)]
    var index = IntrusiveTreap(Span(rows))
    index.insert(0)
    var matches = index.between(7, 8).copy()
    index.insert(1)
    for slot in matches:
        print(slot)
