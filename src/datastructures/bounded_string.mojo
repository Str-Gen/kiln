"""Inline byte strings. See docs/blue1/bounded_string.md."""

from std.collections import Array
from std.memory import unsafe_memmove


struct BoundedString[N: Int](Copyable, Movable, Sized):
    """Fixed byte capacity. All edits preserve the initialized prefix."""

    var _bytes: Array[UInt8, Self.N]
    var _size: Int

    def __init__(out self):
        comptime assert Self.N >= 0
        self._bytes = Array[UInt8, Self.N](fill=0)
        self._size = 0

    def __len__(self) -> Int:
        return self._size

    def capacity(self) -> Int:
        return Self.N

    def __getitem__(self, i: Int) raises -> UInt8:
        if i < 0 or i >= len(self):
            raise Error("byte index out of bounds")
        return self._bytes[i]

    def _check(self, start: Int, stop: Int) raises:
        if start < 0 or stop < start or stop > len(self):
            raise Error("invalid byte interval")

    def slice(self, start: Int, stop: Int) raises -> Self:
        """Independent same-capacity substring. O(N) including initialization.
        """
        self._check(start, stop)
        var s = Self()
        s._size = stop - start
        for i in range(len(s)):
            s._bytes[i] = self._bytes[start + i]
        return s^

    def replace(
        mut self, start: Int, stop: Int, data: ImmSpan[UInt8, _]
    ) raises:
        """Replace [start,stop) with borrowed bytes, shifting the suffix once.
        """
        self._check(start, stop)
        var delta = len(data) - (stop - start)
        if delta > Self.N - len(self):
            raise Error("byte capacity exceeded")
        var suffix = len(self) - stop
        if delta != 0 and suffix:
            # Both ranges are within the initialized byte array after the
            # capacity check. The destination starts at start + len(data).
            # Only memmove uses this untracked destination. It cannot escape.
            var p = self._bytes.unsafe_ptr()
            unsafe_memmove(
                dest=p.unsafe_offset(stop + delta).unsafe_origin_cast[
                    MutUntrackedOrigin
                ](),
                src=p.unsafe_offset(stop),
                count=suffix,
            )
        for i in range(len(data)):
            self._bytes[start + i] = data[i]
        self._size += delta

    def replace_slice(
        mut self, start: Int, stop: Int, first: Int, last: Int
    ) raises:
        """Use the original [first,last) even for overlapping edits. O(N)."""
        var snapshot = self.slice(first, last)
        self.replace(start, stop, Span(snapshot._bytes)[: len(snapshot)])

    def erase(mut self, start: Int, stop: Int) raises:
        """Remove [start,stop), O(1 + suffix length)."""
        self.replace(start, stop, "".as_bytes())

    def append(mut self, data: ImmSpan[UInt8, _]) raises:
        """Copy bytes to the end in O(1 + input length)."""
        var n = len(self)
        self.replace(n, n, data)
