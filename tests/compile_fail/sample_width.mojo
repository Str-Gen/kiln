"""Reject an invalid lane count before any sorting work."""
from datastructures import sample_sort


def main() raises:
    var items: List[Int32] = [3, 2, 1]
    sample_sort[width=3](items)
