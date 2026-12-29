"""All views of a shared list lend only immutable cells."""
from datastructures import SharedTraversal


def main() raises:
    var cursor = SharedTraversal[Int]([1, 2])
    cursor[1] = 0
