"""A move-only value with observable transfers and per-ID destruction."""

from std.memory import ArcPointer


struct LifetimeProbe(Movable):
    var id: Int
    var destroyed: ArcPointer[List[Int]]
    var moves: ArcPointer[Int]

    def __init__(
        out self,
        id: Int,
        destroyed: ArcPointer[List[Int]],
        moves: ArcPointer[Int],
    ):
        self.id = id
        self.destroyed = destroyed
        self.moves = moves

    def __init__(out self, *, deinit move: Self):
        self.id = move.id
        self.destroyed = move.destroyed^
        self.moves = move.moves^
        self.moves[] += 1

    def __deinit__(deinit self):
        self.destroyed[][self.id] += 1
