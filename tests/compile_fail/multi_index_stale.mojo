"""An old range cannot be iterated after erasure."""

from record_fixture import Item
from datastructures import MultiIndex


def main() raises:
    var items = MultiIndex[Item]()
    _ = items.insert(Item(1))
    var cursor = items.range(0, 3)
    _ = items.erase(1)
    for row in cursor:
        print(row.key)
