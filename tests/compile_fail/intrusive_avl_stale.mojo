"""A borrowed equivalent range cannot survive a structural edit."""

from datastructures import AVLNode, IntrusiveAVL


def main() raises:
    var rows = [AVLNode(7, 42), AVLNode(7, 12)]
    var index = IntrusiveAVL(Span(rows))
    index.insert(0)
    var matches = index.equal_range(7)
    index.insert(1)
    for slot in matches:
        print(slot)
