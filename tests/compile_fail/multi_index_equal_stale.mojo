"""A secondary group still borrows both rows and links."""
from record_fixture import Item
from datastructures import MultiIndex


def main() raises:
    var items = MultiIndex[Item]()
    _ = items.insert(Item(1))
    var group = items.equal_range(1)
    _ = items.erase(1)
    for row in group:
        print(row.key)
