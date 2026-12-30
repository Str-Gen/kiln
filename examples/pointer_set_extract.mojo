"""Extract and reindex an object without reallocating it."""

from std.memory import OwnedPointer, Pointer
from datastructures import PointerHashSet, PointerKey


struct ByValue(PointerKey):
    comptime Element = Int
    comptime Key = Int

    @staticmethod
    def key(value: Int) -> Int:
        return value


def main() raises:
    var items = PointerHashSet[ByValue]()
    _ = items.add(OwnedPointer(3))
    var address = Int(Pointer(to=items[3]))
    var item = items.extract(3)
    if item:
        item.value()[] += 1
        _ = items.try_insert(item)
    print(3 in items, 4 in items, address == Int(Pointer(to=items[4])))
