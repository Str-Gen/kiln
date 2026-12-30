"""Monotone unsigned priority queue. See docs/blue1/radix_heap.md."""

from std.bit import bit_width, count_trailing_zeros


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
    # Least priority in each bucket, or UInt64.max if it is empty.
    var _minima: Array[UInt64, 65]
    # Bit b-1 marks a nonempty bucket b. Bucket 0 is checked directly.
    var _occupied: UInt64
    var _size: Int
    var _base: UInt64
    var _moved: Int

    def __init__(out self):
        """Start empty at priority zero in O(65)."""
        self._buckets = List[List[Self.Entry]](capacity=65)
        for _ in range(65):
            self._buckets.append(List[Self.Entry]())
        self._minima = Array[UInt64, 65](fill=UInt64.max)
        self._occupied = 0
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
        self._place(Self.Entry(priority, value^))
        self._size += 1

    def _place(mut self, var entry: Self.Entry):
        var b = _bucket(entry.priority, self._base)
        self._minima[b] = min(self._minima[b], entry.priority)
        if b:
            self._occupied |= UInt64(1) << UInt64(b - 1)
        self._buckets[b].append(entry^)

    def _first(self) raises -> Int:
        if self._buckets[0]:
            return 0
        if not self._occupied:
            raise Error("empty radix heap")
        return Int(count_trailing_zeros(self._occupied)) + 1

    def peek_priority(self) raises -> UInt64:
        """Read a minimum without changing last. Worst-case O(1). Reject empty.
        """
        return self._minima[self._first()]

    def pop(mut self) raises -> Self.Entry:
        """Own one minimum and advance the lower bound. Reject empty.

        O(n+1) worst. An entry moves at most 64 times, so O(64) amortized
        per entry across a push/pop sequence.
        """
        var b = self._first()
        self._moved = len(self._buckets[b]) if b else 0
        if b:
            self._base = self._minima[b]
            self._minima[b] = UInt64.max
            self._occupied &= ~(UInt64(1) << UInt64(b - 1))
            # All keys in b share their highest differing bit. Every
            # destination is strictly below b, hence initially empty.
            while self._buckets[b]:
                self._place(self._buckets[b].pop())
        self._size -= 1
        var result = self._buckets[0].pop()
        if not self._buckets[0]:
            self._minima[0] = UInt64.max
        return result^
