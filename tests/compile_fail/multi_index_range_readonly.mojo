"""Iteration must not allow edits to indexed keys."""

from record_fixture import Item
from datastructures import MultiIndex


def main() raises:
    var items = MultiIndex[Item]()
    _ = items.insert(Item(1))
    for ref row in items.range(0, 3):
        row.key = 42
