"""An iterator copy must not traverse hooks after unlinking a slot."""

from datastructures import TreapNode, IntrusiveTreap


def main() raises:
    var rows = [TreapNode(7, 1, 42)]
    var tree = IntrusiveTreap(Span(rows))
    tree.insert(0)
    var matches = tree.equal_range(7)
    var previous = matches.copy()
    _ = tree.unlink(0)
    for slot in previous:
        print(slot)
