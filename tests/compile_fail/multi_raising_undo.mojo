"""An in-place rollback must succeed without raising."""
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


def main() raises:
    var items = MultiIndex[Item]()

    def change(mut row: Item):
        row.id += 1

    def undo(mut row: Item) raises:
        raise Error("undo")

    _ = items.modify(0, change, rollback=undo)
