"""Byte edits with a movable gap. See docs/blue1/gap_buffer.md."""

from std.collections import ImmSpan


struct GapBuffer(Copyable, Movable, Sized):
    """Own two runs of arbitrary bytes around an insertion cursor.

    Storage and independent copying cost O(capacity+1). Erasure just
    enlarges the gap. It does not wipe its contents or shrink storage.
    All checked errors leave the state intact. End all view borrows
    before editing, moving or destroying the owner.
    """

    var _bytes: List[UInt8]
    var _first: Int
    var _last: Int

    def __init__(out self):
        """Create an empty buffer in O(1)."""
        self._bytes = List[UInt8]()
        self._first = 0
        self._last = 0

    def __init__(out self, values: List[UInt8]):
        """Copy the live bytes with cursor at end. Empty is valid. O(n+1)."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[UInt8, _]):
        """Copy a borrowed span in O(n+1) time and space. Empty is valid."""
        self._bytes = List[UInt8](capacity=len(values))
        self._bytes.extend(values)
        self._first = len(values)
        self._last = len(values)

    def __len__(self) -> Int:
        """Live byte length in O(1). Zero when empty."""
        return len(self._bytes) - self.gap_size()

    def cursor(self) -> Int:
        """Number of bytes before the gap in O(1). Zero when empty."""
        return self._first

    def gap_size(self) -> Int:
        """Number of free bytes in O(1), possibly nonzero when empty."""
        return self._last - self._first

    def left_view(self) -> Span[UInt8, origin_of(self._bytes[0])]:
        """Borrow the prefix, possibly empty, until the next edit. O(1)."""
        return self._bytes[: self._first]

    def right_view(self) -> Span[UInt8, origin_of(self._bytes[0])]:
        """Borrow the suffix, possibly empty, until the next edit. O(1)."""
        return self._bytes[self._last :]

    def to_list(self) -> List[UInt8]:
        """Copy both runs to an independent List in O(n+1) time and space."""
        var result = List[UInt8](capacity=len(self))
        result.extend(self.left_view())
        result.extend(self.right_view())
        return result^

    def get(self, i: Int) raises -> UInt8:
        """Copy byte i in O(1). Require 0 <= i < len(self)."""
        if i < 0 or i >= len(self):
            raise Error("invalid gap buffer position")
        return self._bytes[i if i < self._first else i + self.gap_size()]

    def move_to(mut self, i: Int) raises -> Int:
        """Move to 0 <= i <= len(self). Return existing bytes shifted.

        O(1+distance) time, O(1) space. A zero-width gap moves in O(1).
        """
        if i < 0 or i > len(self):
            raise Error("invalid cursor position")
        if self._first == self._last:
            self._first = i
            self._last = i
            return 0
        var distance = max(i, self._first) - min(i, self._first)
        # When source and destination overlap, move away from the gap.
        while self._first > i:
            self._first -= 1
            self._last -= 1
            self._bytes[self._last] = self._bytes[self._first]
        while self._first < i:
            self._bytes[self._first] = self._bytes[self._last]
            self._first += 1
            self._last += 1
        return distance

    def reserve_gap(mut self, count: Int) raises -> Int:
        """Ensure count free bytes and return old live bytes relocated.

        Require 0 <= count <= Int.max - len(self). O(1) if the gap
        suffices, otherwise O(n+count) time and temporary space.
        """
        var n = len(self)
        if count < 0 or count > Int.max - n:
            raise Error("invalid gap capacity")
        if count <= self.gap_size():
            return 0
        var old = len(self._bytes)
        var doubled = 2 * old if old <= Int.max // 2 else Int.max
        var size = max(max(8, doubled), n + count)
        var next = List[UInt8](length=size, fill=0)
        var suffix = old - self._last
        var start = size - suffix
        for j in range(self._first):
            next[j] = self._bytes[j]
        for j in range(suffix):
            next[start + j] = self._bytes[self._last + j]
        self._bytes = next^
        self._last = start
        return n

    def insert(mut self, byte: UInt8) raises -> Int:
        """Write and advance by one. Return existing bytes relocated.

        Reject length overflow. Amortized O(1), worst O(n+1) on growth.
        """
        var moved = self.reserve_gap(1)
        self._bytes[self._first] = byte
        self._first += 1
        return moved

    def insert_all(mut self, values: List[UInt8]) raises -> Int:
        """Copy k bytes as for the span overload. Amortized O(k+1)."""
        return self.insert_all(Span(values))

    def insert_all(mut self, values: ImmSpan[UInt8, _]) raises -> Int:
        """Copy k bytes and advance by k. Empty does nothing.

        Return existing bytes relocated. Reject length overflow. Cost
        O(k+1) amortized and O(1+n+k) worst-case on growth.
        """
        var moved = self.reserve_gap(len(values))
        for x in values:
            self._bytes[self._first] = x
            self._first += 1
        return moved

    def delete_before(mut self, count: Int = 1) raises:
        """Erase count preceding bytes and back up. Require 0 <= count <= cursor. O(1).
        """
        if count < 0 or count > self._first:
            raise Error("deletion before beginning")
        self._first -= count

    def delete_after(mut self, count: Int = 1) raises:
        """Erase count following bytes with fixed cursor. Require 0 <= count <= suffix length. O(1).
        """
        if count < 0 or count > len(self._bytes) - self._last:
            raise Error("deletion past end")
        self._last += count
