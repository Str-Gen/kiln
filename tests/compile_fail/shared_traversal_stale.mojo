"""A borrowed element must not escape replacement of its last owner."""
from datastructures import SharedTraversal


def main() raises:
    var cursor = SharedTraversal[Int]([1, 2])
    ref saved = cursor.__next__()
    cursor = SharedTraversal[Int]([])
    print(saved, len(cursor))
