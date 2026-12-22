"""Monotone unsigned priority queue. See docs/blue1/radix_heap.md."""

from std.bit import bit_width


@fieldwise_init
struct RadixEntry[T: Movable & Deinitable](Movable):
    """Own a popped priority and payload. O(1) space plus payload."""

    var priority: UInt64
    var value: Self.T


def _bucket(key: UInt64, base: UInt64) -> Int:
    return Int(bit_width(key ^ base))


struct RadixHeap[T: Movable & Deinitable](Movable, Sized):
    """Own entries in 65 buckets by highest differing bit. Ties are unstable.

    Use a fresh heap to reset the lower bound. O(65*(1+peak length))
    storage. No payload copies. Costs assume unit moves.
    """

    comptime Entry = RadixEntry[Self.T]
    var _buckets: List[List[Self.Entry]]
    var _size: Int
    var _base: UInt64
    var _moved: Int

    def __init__(out self):
        """Start empty at priority zero in O(65)."""
        self._buckets = List[List[Self.Entry]](capacity=65)
        for _ in range(65):
            self._buckets.append(List[Self.Entry]())
        self._size = 0
        self._base = 0
        self._moved = 0

    def __len__(self) -> Int:
        """Return the number of live entries in O(1)."""
        return self._size

    def last(self) -> UInt64:
        """Return the last popped priority or initial zero in O(1)."""
        return self._base

    def last_redistributed(self) -> Int:
        """Count rebucketed entries in the last successful pop, initially zero. O(1).
        """
        return self._moved

    def push(mut self, priority: UInt64, var value: Self.T) raises:
        """Consume a value. Reject priorities below last even after draining.

        No queue change on rejection. Amortized O(1), O(n+1) worst on growth.
        """
        if priority < self._base:
            raise Error("priority below last pop")
        var b = _bucket(priority, self._base)
        self._buckets[b].append(Self.Entry(priority, value^))
        self._size += 1

    def _first(self) raises -> Int:
        for i in range(65):
            if self._buckets[i]:
                return i
        raise Error("empty radix heap")

    def _minimum(self, i: Int) -> UInt64:
        var best = UInt64.max
        for j in range(len(self._buckets[i])):
            ref item = self._buckets[i][j]
            best = min(best, item.priority)
        return best

    def peek_priority(self) raises -> UInt64:
        """Read a minimum without changing last. O(65+n) worst. Reject empty."""
        var b = self._first()
        return self._minimum(b) if b else self._base

    def pop(mut self) raises -> Self.Entry:
        """Own one minimum and advance the lower bound. Reject empty.

        O(n+65) worst, O(65) amortized per entry across a push/pop sequence.
        """
        var b = self._first()
        self._moved = len(self._buckets[b]) if b else 0
        if b:
            self._base = self._minimum(b)
            # All keys in b share their highest differing bit. Every
            # destination is strictly below b, hence initially empty.
            while self._buckets[b]:
                var item = self._buckets[b].pop()
                var target = _bucket(item.priority, self._base)
                self._buckets[target].append(item^)
        self._size -= 1
        return self._buckets[0].pop()
