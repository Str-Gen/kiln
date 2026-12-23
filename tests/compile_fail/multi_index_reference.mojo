"""An old point lookup cannot be used after replacement."""

from record_fixture import Item
from datastructures import MultiIndex


def main() raises:
    var items = MultiIndex[Item]()
    _ = items.insert(Item(1))
    ref item = items[1]
    _ = items.replace(1, Item(2))
    print(item.key)
