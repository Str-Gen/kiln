"""Reject excess fields before instantiating an out-of-range tuple access."""
from datastructures import IndexedRecord, MultiIndex


@fieldwise_init
struct Item(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Tuple[Int, String]
    var id: Int

    def primary_key(self) -> Int:
        return self.id

    def secondary_key(self) -> Self.Secondary:
        return (self.id, String("ok"))


def main():
    var items = MultiIndex[Item]()
    for row in items.prefix((Int(1), String("ok"), Int(0))):
        print(row.id)
