"""Keep the first job for each name."""

from std.memory import OwnedPointer
from datastructures import PointerKey, PointerHashSet


@fieldwise_init
struct Job(Movable):
    var name: String
    var priority: Int


struct ByName(PointerKey):
    comptime Element = Job
    comptime Key = String

    @staticmethod
    def key(value: Job) -> String:
        return value.name.copy()


def main() raises:
    var jobs = PointerHashSet[ByName]()
    print(jobs.add(OwnedPointer(Job("pack", 3))))
    print(jobs.add(OwnedPointer(Job("pack", 2))))
    jobs.reserve(500)
    print(jobs["pack"].priority)
