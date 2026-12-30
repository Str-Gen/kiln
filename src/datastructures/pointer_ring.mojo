"""Bounded circular storage for unique, address-stable owners."""

from std.memory import OwnedPointer
from .circular_buffer import CircularBuffer


struct PointerCircularBuffer[T: Deinitable](Movable, Sized):
    """Own separately allocated payloads in fixed circular storage.

    Only owners move. End borrows before structural edits, moves
    or destruction. O(capacity+1) slots in addition to the payloads.
    Move in O(1), drop in O(n+1) plus payload destruction.
    """

    var _items: CircularBuffer[OwnedPointer[Self.T]]

    def __init__(out self, capacity: Int) raises:
        """Reserve empty slots once. Raise for negative capacity or size overflow.
        """
        self._items = CircularBuffer[OwnedPointer[Self.T]](capacity)

    def capacity(self) -> Int:
        """Return the fixed number of slots, possibly zero, in O(1)."""
        return self._items.capacity()

    def __len__(self) -> Int:
        """Return the number of resident owners in O(1)."""
        return len(self._items)

    def __getitem__(ref self, i: Int) raises -> ref[self._items[0][]] Self.T:
        """Borrow the payload in O(1), raising unless 0 <= i < len(self)."""
        return self._items[i][]

    def append(
        mut self, var owner: OwnedPointer[Self.T]
    ) -> Optional[OwnedPointer[Self.T]]:
        """Push right in O(1). Return evicted left, input at zero, or None."""
        return self._items.append(owner^)

    def appendleft(
        mut self, var owner: OwnedPointer[Self.T]
    ) -> Optional[OwnedPointer[Self.T]]:
        """Push left in O(1). Return evicted right, input at zero, or None."""
        return self._items.appendleft(owner^)

    def pop(mut self) raises -> OwnedPointer[Self.T]:
        """Transfer the rightmost owner in O(1). Raise unchanged on empty."""
        return self._items.pop()

    def popleft(mut self) raises -> OwnedPointer[Self.T]:
        """Transfer the leftmost owner in O(1). Raise unchanged on empty."""
        return self._items.popleft()

    def clear(mut self):
        """Free all objects in O(n+1) plus destructors. Keep capacity."""
        self._items.clear()
