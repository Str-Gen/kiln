"""Index-linked deque with generational keys. See docs/blue1/linked_deque.md."""

from std.sys import size_of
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

    def enqueue(mut self, var value: Self.T) -> SlotKey:
        """Own a value at the back. Textbook queue name for append."""
        return self.append(value^)

    def dequeue(mut self) raises -> Self.T:
        """Move out the first value. Textbook queue name for popleft."""
        return self.popleft()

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

    def _index_or_end(self, key: Optional[SlotKey]) raises -> Int:
        if key:
            return self._arena._index(key.value())
        return -1

    def _before(self, i: Int) -> Int:
        return self._tail if i == -1 else self._link(i).prev

    def _range(
        self, first: Optional[SlotKey], stop: Optional[SlotKey], anchor: Int
    ) raises -> Tuple[Int, Int, Int, Bool]:
        var start = self._index_or_end(first)
        var end = self._index_or_end(stop)
        var i = start
        var n = 0
        var inside = anchor == end
        while i != end:
            if i == -1:
                raise Error("linked deque stop is not reachable")
            inside = inside or i == anchor
            n += 1
            i = self._link(i).next
        return start, end, n, inside

    def splice_before(
        mut self,
        anchor: Optional[SlotKey],
        first: Optional[SlotKey],
        stop: Optional[SlotKey],
    ) raises:
        """Relink [first, stop) before anchor in this deque. None means end.

        Check anchor, first, stop and reachability before any mutation.
        An anchor within the range or at stop leaves the chain unchanged.
        O(k+1) validation, O(1) relink and space. Preserve every key.
        """
        var dst = self._index_or_end(anchor)
        var (start, end, n, inside) = self._range(first, stop, dst)
        if n == 0 or inside:
            return
        var last = self._before(end)
        self._connect(self._before(start), end)
        self._connect(self._before(dst), start)
        self._connect(last, dst)

    def transfer_before(
        mut self,
        anchor: Optional[SlotKey],
        mut source: Self,
        first: Optional[SlotKey],
        stop: Optional[SlotKey],
    ) raises -> List[SlotKey]:
        """Move [first, stop) from another deque and return new keys in order.

        Insert before anchor. None means the corresponding end. Check anchor,
        first, stop and reachability before mutation. Invalidate exactly the
        transferred keys. Amortized O(k+1), O(s+k+1) on destination growth,
        O(k+1) result space. Allocation failure follows List.
        """
        var dst = self._index_or_end(anchor)
        var (i, end, n, _) = source._range(first, stop, -1)
        if n > Int.max // size_of[SlotKey]():
            raise Error("too many linked deque keys")
        self._arena._reserve_additional(n)
        var keys = List[SlotKey](capacity=n)
        if n:
            source._connect(source._before(i), end)
            var left = self._before(dst)
            while i != end:
                var link = source._arena._remove_at(i)
                i = link.next
                var key = self._arena.insert(
                    _Link[Self.T](left, dst, link^.take())
                )
                self._connect(left, key._slot)
                left = key._slot
                keys.append(key^)
            self._connect(left, dst)
        return keys^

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
