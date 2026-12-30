"""Transfer from an ID index to a name index."""

from std.memory import OwnedPointer
from datastructures import PointerKey, PointerHashSet


@fieldwise_init
struct Job(Movable):
    var id: Int
    var name: String


struct ById(PointerKey):
    comptime Element = Job
    comptime Key = Int

    @staticmethod
    def key(value: Job) -> Int:
        return value.id


struct ByName(PointerKey):
    comptime Element = Job
    comptime Key = String

    @staticmethod
    def key(value: Job) -> String:
        return value.name.copy()


def main() raises:
    var pending = PointerHashSet[ById]()
    var active = PointerHashSet[ByName]()
    _ = pending.add(OwnedPointer(Job(1, "ship")))
    _ = pending.add(OwnedPointer(Job(2, "ship")))
    print(active.transfer(pending, 2))
    print(active.transfer(pending, 1))
    print(active["ship"].id, pending[1].name)
