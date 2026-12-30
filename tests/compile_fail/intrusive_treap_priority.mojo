"""Editing a bound priority could silently violate the heap invariant."""

from datastructures import IntrusiveTreap, TreapNode


def main() raises:
    var rows = [TreapNode(1, 2, 3)]
    var tree = IntrusiveTreap(Span(rows))
    tree.priority(0) = 0
    print(tree.priority(0))
