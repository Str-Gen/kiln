"""Index-linked deque with generational keys. See docs/blue1/linked_deque.md."""

from .slot_arena import SlotArena, SlotKey


@fieldwise_init
struct _Link[T: Movable & Deinitable](Movable):
    var prev: Int
    var next: Int
    var value: Self.T

    def take(deinit self) -> Self.T:
        return self.value^


struct LinkedDeque[T: Movable & Deinitable](Movable, Sized):
    """Own values in a doubly linked slot chain. Keys survive owner moves.

    End borrows before structural changes, moves or destruction. O(s+1)
    storage at s allocated slots. Relinking leaves values in place.
    """

    var _arena: SlotArena[_Link[Self.T]]
    var _head: Int
    var _tail: Int

    def __init__(out self):
        """Create an empty deque in O(1)."""
        self._arena = SlotArena[_Link[Self.T]]()
        self._head = -1
        self._tail = -1

    def __len__(self) -> Int:
        """Count live links in O(1)."""
        return len(self._arena)

    def contains(self, key: SlotKey) -> Bool:
        """Check owner and liveness in O(1)."""
        return self._arena.contains(key)

    def _key(self, i: Int) -> Optional[SlotKey]:
        if i == -1:
            return None
        return self._arena._key(i)

    def front_key(self) -> Optional[SlotKey]:
        """Own the first key or None when empty. O(1)."""
        return self._key(self._head)

    def back_key(self) -> Optional[SlotKey]:
        """Own the last key or None when empty. O(1)."""
        return self._key(self._tail)

    def next_key(self, key: SlotKey) raises -> Optional[SlotKey]:
        """Own the successor or None at the end. Reject invalid keys. O(1)."""
        return self._key(self._arena[key].next)

    def previous_key(self, key: SlotKey) raises -> Optional[SlotKey]:
        """Own the predecessor or None at the start. Reject invalid keys. O(1).
        """
        return self._key(self._arena[key].prev)

    def __getitem__(
        ref self, key: SlotKey
    ) raises -> ref[self._arena._slots[0].value.value().value] Self.T:
        """Borrow one live value in O(1). Reject stale or foreign keys."""
        return self._arena[key].value

    def _link(
        ref self, i: Int
    ) -> ref[self._arena._slots[0].value.value()] _Link[Self.T]:
        return self._arena._slots[i].value.value()

    def _connect(mut self, left: Int, right: Int):
        # A missing endpoint denotes the exterior of the chain.
        if left == -1:
            self._head = right
        else:
            self._link(left).next = right
        if right == -1:
            self._tail = left
        else:
            self._link(right).prev = left

    def append(mut self, var value: Self.T) -> SlotKey:
        """Move to a fresh tail slot. Amortized O(1), worst O(s) growth."""
        var prev = self._tail
        var key = self._arena.insert(_Link[Self.T](prev, -1, value^))
        self._connect(prev, key._slot)
        self._tail = key._slot
        return key^

    def appendleft(mut self, var value: Self.T) -> SlotKey:
        """Move to a fresh head slot. Amortized O(1), worst O(s) growth."""
        var next = self._head
        var key = self._arena.insert(_Link[Self.T](-1, next, value^))
        self._connect(key._slot, next)
        self._head = key._slot
        return key^

    def _move(mut self, key: SlotKey, anchor: SlotKey, after: Bool) raises:
        var i = self._arena._index(key)
        var j = self._arena._index(anchor)
        if i == j:
            return
        var prev = self._link(i).prev
        var next = self._link(i).next
        self._connect(prev, next)
        # Read the anchor's neighbor only after unlinking, including
        # when the moving link was already that neighbor.
        var left = j if after else self._link(j).prev
        var right = self._link(j).next if after else j
        self._connect(left, i)
        self._connect(i, right)

    def move_before(mut self, key: SlotKey, anchor: SlotKey) raises:
        """Relink key before anchor in O(1). Validate both first. Self is a no-op.
        """
        self._move(key, anchor, False)

    def move_after(mut self, key: SlotKey, anchor: SlotKey) raises:
        """Relink key after anchor in O(1). Validate both first. Self is a no-op.
        """
        self._move(key, anchor, True)

    def remove(mut self, key: SlotKey) raises -> Self.T:
        """Unlink and move out a value in O(1). Reject stale or foreign keys."""
        var link = self._arena.remove(key)
        self._connect(link.prev, link.next)
        return link^.take()

    def pop(mut self) raises -> Self.T:
        """Unlink and move out the last value in O(1). Reject empty."""
        if self._tail == -1:
            raise Error("empty linked deque")
        return self.remove(self._arena._key(self._tail))

    def popleft(mut self) raises -> Self.T:
        """Unlink and move out the first value in O(1). Reject empty."""
        if self._head == -1:
            raise Error("empty linked deque")
        return self.remove(self._arena._key(self._head))
