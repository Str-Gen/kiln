"""Contiguous values behind stable keys. See docs/blue1/dense_slot_map.md."""

from .slot_arena import SlotArena, SlotKey


struct DenseSlotMap[T: Movable & Deinitable](Movable, Sized):
    """Own contiguous values in unstable row order. Keys survive owner moves.

    Storage O(1+slots ever allocated). Finish borrows before structural
    changes or moves. Row numbers can change on removal.
    """

    var _locations: SlotArena[Int]
    var _values: List[Self.T]
    var _slots: List[Int]

    def __init__(out self):
        """Create an empty map in O(1)."""
        self._locations = SlotArena[Int]()
        self._values = List[Self.T]()
        self._slots = List[Int]()

    def __len__(self) -> Int:
        """Count live rows in O(1)."""
        return len(self._values)

    def contains(self, key: SlotKey) -> Bool:
        """Check the key belongs to a live row here in O(1)."""
        return self._locations.contains(key)

    def index(self, key: SlotKey) raises -> Int:
        """Return the current dense index in O(1). Reject stale or foreign keys.
        """
        return self._locations[key]

    def key_at(self, i: Int) raises -> SlotKey:
        """Own a key for row 0 <= i < len(self), else raise. O(1)."""
        if i < 0 or i >= len(self):
            raise Error("dense index outside live rows")
        return self._locations._key(self._slots[i])

    def values(self) -> type_of(Span(self._values)):
        """Borrow all live rows as a read-only span in O(1), possibly empty."""
        return Span(self._values)

    def __getitem__(
        ref self, key: SlotKey
    ) raises -> ref[self._values[0]] Self.T:
        """Borrow a value in O(1). Reject stale or foreign keys."""
        var i = self.index(key)
        return self._values[i]

    def insert(mut self, var value: Self.T) -> SlotKey:
        """Append by move in amortized O(1), worst O(slots) on growth."""
        var key = self._locations.insert(len(self))
        self._values.append(value^)
        self._slots.append(key._slot)
        return key^

    def remove(mut self, key: SlotKey) raises -> Self.T:
        """Return the removed value by move in O(1). Fill the hole from the end.

        Reject stale or foreign keys before mutation. Preserve all other keys.
        """
        var i = self._locations.remove(key)
        var last = len(self) - 1
        var slot = self._slots.pop()
        if i != last:
            self._values.swap_elements(i, last)
            self._slots[i] = slot
            # The last row was live and distinct from the removed slot.
            self._locations._slots[slot].value.value() = i
        return self._values.pop()
