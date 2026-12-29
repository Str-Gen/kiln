"""A bound key cannot be changed through the tree view."""

from datastructures import AVLNode, IntrusiveAVL


def main() raises:
    var rows = [AVLNode(7, 42)]
    var index = IntrusiveAVL(Span(rows))
    index.key(0) = 3
    print(index.key(0))
