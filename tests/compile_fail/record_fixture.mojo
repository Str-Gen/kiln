"""An indexed record for borrow checking."""

from datastructures import IndexedRecord


@fieldwise_init
struct Item(IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Int
    var key: Int

    def primary_key(self) -> Int:
        return self.key

    def secondary_key(self) -> Int:
        return self.key
