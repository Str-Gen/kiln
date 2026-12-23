"""Lookup must not allow edits to indexed keys."""

from record_fixture import Item
from datastructures import MultiIndex


def main() raises:
    var items = MultiIndex[Item]()
    _ = items.insert(Item(1))
    items[1].key = 42
