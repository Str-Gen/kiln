"""Bounded integer queue with hierarchical occupancy. See docs/blue1/bucket_queue.md."""

from std.collections import Deque
from std.sys import size_of
from .dynamic_bitset import DynamicBitSet


@fieldwise_init
struct BucketEntry[T: Movable & Deinitable](Movable):
    """Own a removed priority and value. O(1) space plus payload."""

    var priority: Int
    var value: Self.T


struct BucketQueue[T: Movable & Deinitable](Movable, Sized):
    """Minimum queue over [0,u) with FIFO ties. No payload copies.

    One bit per bucket, summarized by one bit per occupied word at
    successive levels. Let h = O(1+log_64(u+1)) count levels.
    """

    comptime Row = Optional[Deque[Self.T]]
    var _rows: List[Self.Row]
    var _levels: List[DynamicBitSet]
    var _size: Int

    def __init__(out self, limit: Int) raises:
        """Create an empty queue in O(u+1). Reject invalid or oversized limits.
        """
        if limit < 0 or limit > Int.max // size_of[Self.Row]():
            raise Error("invalid bucket limit")
        self._size = 0
        self._rows = List[Self.Row](capacity=limit)
        for _ in range(limit):
            self._rows.append(None)
        self._levels = List[DynamicBitSet]()
        var n = limit
        while n:
            self._levels.append(DynamicBitSet(n))
            if n <= 64:
                break
            n = 1 + (n - 1) // 64

    def __len__(self) -> Int:
        """Count queued entries in O(1), including ties."""
        return self._size

    def limit(self) -> Int:
        """Return the exclusive upper priority bound in O(1)."""
        return len(self._rows)

    def _mark(mut self, var i: Int, present: Bool) raises:
        for j in range(len(self._levels)):
            ref bits = self._levels[j]
            bits.set(i, present)
            i //= 64
            if not present and bits._words[i] != 0:
                break

    def push(mut self, priority: Int, var value: Self.T) raises:
        """Consume a value. O(h) amortized, O(h+bucket length) on growth.

        Reject out-of-range keys and total size overflow before mutation.
        """
        if priority < 0 or priority >= self.limit() or self._size == Int.max:
            raise Error("invalid bucket insertion")
        if not self._rows[priority]:
            self._rows[priority] = Deque[Self.T](
                capacity=2, min_capacity=2, shrink=False
            )
            self._mark(priority, True)
        self._rows[priority].value().append(value^)
        self._size += 1

    def peek_priority(self) raises -> Int:
        """Return the least occupied priority in O(h). Reject empty."""
        if not self._size:
            raise Error("empty bucket queue")
        var i = 0
        for j in range(len(self._levels) - 1, -1, -1):
            # The summary guarantees this very word has a set bit.
            i = self._levels[j]._find_from(64 * i)
        return i

    def pop(mut self) raises -> BucketEntry[Self.T]:
        """Move out the oldest item at the least priority in O(h). Reject empty.
        """
        var i = self.peek_priority()
        return self.pop_at(i)

    def occupied(self, i: Int) raises -> Bool:
        """Test whether bucket i has entries in O(1). Invalid priority raises.
        """
        if i < 0 or i >= self.limit():
            raise Error("invalid bucket priority")
        return Bool(self._rows[i])

    def pop_at(mut self, i: Int) raises -> BucketEntry[Self.T]:
        """Move out the oldest item at priority i, even above the minimum.

        O(h) worst time. Reject invalid or empty rows before mutation.
        """
        if not self.occupied(i):
            raise Error("empty priority row")
        var value = self._rows[i].value().popleft()
        if not self._rows[i].value():
            self._rows[i] = None
            self._mark(i, False)
        self._size -= 1
        return BucketEntry[Self.T](i, value^)
