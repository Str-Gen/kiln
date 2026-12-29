"""An iterator copy must not traverse hooks after unlinking a slot."""

from datastructures import AVLNode, IntrusiveAVL


def main() raises:
    var rows = [AVLNode(7, 42)]
    var tree = IntrusiveAVL(Span(rows))
    tree.insert(0)
    var matches = tree.equal_range(7)
    var previous = matches.copy()
    _ = tree.unlink(0)
    for slot in previous:
        print(slot)
