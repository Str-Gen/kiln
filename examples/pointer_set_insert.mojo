"""Reroute a duplicate without making another allocation."""

from std.memory import OwnedPointer
from datastructures import PointerHashSet, PointerKey


struct ByLastDigit(PointerKey):
    comptime Element = Int
    comptime Key = Int

    @staticmethod
    def key(value: Int) -> Int:
        return value % 10


def main() raises:
    var set = PointerHashSet[ByLastDigit]()
    _ = set.add(OwnedPointer(12))
    var pending = set.insert(OwnedPointer(42))
    if pending:
        pending.value()[] += 1
        print(set.try_insert(pending))
    print(set[2], set[3])
