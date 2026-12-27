"""Generational keys over a reusable slot array. See docs/blue1/slot_arena.md."""

from std.memory import ArcPointer
from std.sys import size_of


@fieldwise_init
struct SlotKey(Copyable, Equatable, Movable):
    """Opaque owner, slot and generation. Copy and compare in O(1).

    A key retains an identity allocation independent of any payload.
    Use only unmodified keys obtained from the owning container.
    """

    var _owner: ArcPointer[Int]
    var _slot: Int
    var _generation: Int

    def __eq__(self, other: Self) -> Bool:
        """Compare identities even after erasure, without validating liveness.
        """
        return (
            self._slot == other._slot
            and self._generation == other._generation
            and self._owner is other._owner
        )


@fieldwise_init
struct _Slot[T: Movable & Deinitable](Movable):
    var value: Optional[Self.T]
    var generation: Int
    var next: Int


struct SlotArena[T: Movable & Deinitable, max_generation: Int = Int.max](
    Movable, Sized
):
    """Own values by stable keys. Retire a vacant slot at the generation limit.

    Space O(1 + slots ever allocated), no payload copies. Moving the
    arena preserves keys. End borrows before structural changes or moves.
    """

    var _owner: ArcPointer[Int]
    var _slots: List[_Slot[Self.T]]
    var _free: Int
    var _live: Int
    var _retired: Int

    def __init__(out self):
        """Create an empty arena in O(1), starting generations at zero."""
        comptime assert Self.max_generation >= 0
        self._owner = ArcPointer(0)
        self._slots = List[_Slot[Self.T]]()
        self._free = -1
        self._live = 0
        self._retired = 0

    def __len__(self) -> Int:
        """Count live entries in O(1)."""
        return self._live

    def slot_count(self) -> Int:
        """Count live, vacant and retired slots in O(1)."""
        return len(self._slots)

    def retired_count(self) -> Int:
        """Count permanently exhausted slots in O(1)."""
        return self._retired

    def contains(self, key: SlotKey) -> Bool:
        """Check owner, slot, generation and occupancy in O(1)."""
        var i = key._slot
        return (
            self._owner is key._owner
            and 0 <= i
            and i < len(self._slots)
            and self._slots[i].generation == key._generation
            and Bool(self._slots[i].value)
        )

    def _index(self, key: SlotKey) raises -> Int:
        if not self.contains(key):
            raise Error("stale or foreign slot key")
        return key._slot

    def _key(self, i: Int) -> SlotKey:
        # Internal precondition: i is a live slot in this arena.
        return SlotKey(self._owner, i, self._slots[i].generation)

    def __getitem__(
        ref self, key: SlotKey
    ) raises -> ref[self._slots[0].value.value()] Self.T:
        """Borrow a live value in O(1). Reject stale or foreign keys."""
        var i = self._index(key)
        return self._slots[i].value.value()

    def _check_additional(self, count: Int) raises:
        # Bulk users can reject impossible byte counts before starting.
        # Allow room for geometric growth past the required length.
        var limit = Int.max // (2 * size_of[_Slot[Self.T]]())
        if count > limit - self._live - self._retired:
            raise Error("slot storage is not representable")

    def _reserve_additional(mut self, count: Int) raises:
        self._check_additional(count)
        var needed = self._live + self._retired + count
        if needed > self._slots.capacity():
            self._slots.reserve(max(needed, 2 * self._slots.capacity()))

    def insert(mut self, var value: Self.T) -> SlotKey:
        """Move in a value. O(1) reuse, amortized O(1) append, O(slots) growth.
        """
        var i = self._free
        if i < 0:
            i = len(self._slots)
            self._slots.append(_Slot[Self.T](Optional[Self.T](value^), 0, -1))
        else:
            self._free = self._slots[i].next
            self._slots[i].next = -1
            self._slots[i].value = Optional[Self.T](value^)
        self._live += 1
        return self._key(i)

    def remove(mut self, key: SlotKey) raises -> Self.T:
        """Move out a value and invalidate its keys in O(1).

        Reject stale or foreign keys before mutation. Never wrap a generation.
        """
        var i = self._index(key)
        return self._remove_at(i)

    def _remove_at(mut self, i: Int) -> Self.T:
        # Internal precondition: i is a live slot in this arena.
        ref slot = self._slots[i]
        var result = slot.value.take()
        self._live -= 1
        if slot.generation == Self.max_generation:
            self._retired += 1
        else:
            slot.generation += 1
            slot.next = self._free
            self._free = i
        return result^
