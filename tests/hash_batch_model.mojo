"""Independent key representatives and deterministic hash batch fixtures."""
from std.hash import Hasher
from std.memory import ArcPointer
from datastructures import HashEntry


def collide(key: Int) -> UInt64:
    return UInt64.max


def spread(key: Int) -> UInt64:
    return UInt64(key) * 11400714819323198485


def rows(batch: Int) -> List[HashEntry[Int, Int]]:
    var out = List[HashEntry[Int, Int]]()
    for i in range((batch * 13) % 79):
        out.append(
            HashEntry((batch * 29 + i * 17 + i // 7) % 113, batch * 100 + i)
        )
    return out^


@fieldwise_init
struct Key(Copyable, Equatable, Hashable, Movable):
    var rank: Int
    var tag: Int

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank

    def __hash__(self, mut hasher: Some[Hasher]):
        self.rank.__hash__(hasher)


struct Counted(Copyable, Movable):
    var value: Int
    var copies: ArcPointer[Int]

    def __init__(out self, value: Int, copies: ArcPointer[Int]):
        self.value = value
        self.copies = copies

    def __init__(out self, *, copy: Self):
        self.value = copy.value
        self.copies = copy.copies
        self.copies[] += 1
