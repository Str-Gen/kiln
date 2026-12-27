"""A move-only interned label with observable destruction."""
from std.hash import Hasher
from std.memory import ArcPointer


@fieldwise_init
struct Label(Equatable, Hashable, Movable):
    var id: Int
    var drops: ArcPointer[Int]

    def __deinit__(deinit self):
        self.drops[] += 1

    def __eq__(self, other: Self) -> Bool:
        return self.id == other.id

    def __hash__(self, mut h: Some[Hasher]):
        self.id.__hash__(h)
