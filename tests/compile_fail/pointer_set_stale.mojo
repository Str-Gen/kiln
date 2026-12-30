"""A borrow ends before the set relinquishes ownership."""
from std.memory import OwnedPointer
from datastructures import PointerKey, PointerHashSet


struct ByValue(PointerKey):
    comptime Element = Int
    comptime Key = Int

    @staticmethod
    def key(value: Int) -> Int:
        return value


def main() raises:
    var items = PointerHashSet[ByValue]()
    _ = items.add(OwnedPointer(3))
    ref item = items[3]
    var removed = items.extract(3)
    print(item, removed.value()[])
