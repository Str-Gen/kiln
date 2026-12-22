"""Explicit string interning. See docs/blue1/string_pool.md."""
from std.memory import ArcPointer
from .bimap import BiMap
from .hash_map import _default_hash


@fieldwise_init
struct StringID(Copyable, Equatable, Movable):
    """Opaque pool identity and insertion rank."""

    var _owner: ArcPointer[Int]
    var _rank: Int

    def __eq__(self, other: Self) -> Bool:
        return self._rank == other._rank and self._owner is other._owner


struct StringPool[hash_key: def(String) thin -> UInt64 = _default_hash[String]](
    Movable, Sized
):
    """Append-only canonical strings, unique within this pool."""

    var _owner: ArcPointer[Int]
    var _strings: BiMap[String, Int, Self.hash_key]

    def __init__(out self):
        self._owner = ArcPointer(0)
        self._strings = BiMap[String, Int, Self.hash_key]()

    def __len__(self) -> Int:
        return len(self._strings)

    def intern(mut self, s: String) raises -> StringID:
        var rank, _ = self._strings._find_left(s)
        if rank < 0:
            rank = len(self)
            _ = self._strings.insert(s.copy(), rank)
        return StringID(self._owner, rank)

    def resolve(
        self, id: StringID
    ) raises -> ref[self._strings._pairs[0].left] String:
        if (
            not (self._owner is id._owner)
            or id._rank < 0
            or id._rank >= len(self)
        ):
            raise Error("invalid string ID")
        # No removal, so insertion ranks are also dense row positions.
        return self._strings._pairs[id._rank].left
