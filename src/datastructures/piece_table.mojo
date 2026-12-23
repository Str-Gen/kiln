"""Indexed byte runs over two immutable prefixes. See docs/blue1/piece_table.md."""

from std.collections import ImmSpan
from std.sys import size_of


@fieldwise_init
struct _Piece(Copyable, Movable):
    var added: Bool
    var offset: Int
    var length: Int
    var end: Int


def _emit(mut pieces: List[_Piece], added: Bool, offset: Int, length: Int):
    if not length:
        return
    var end = 0
    if len(pieces):
        ref prev = pieces[len(pieces) - 1]
        end = prev.end
        if prev.added == added and prev.offset + prev.length == offset:
            prev.length += length
            prev.end += length
            return
    pieces.append(_Piece(added, offset, length, end + length))


struct PieceTable(Copyable, Movable, Sized):
    """Own original bytes, all additions and p ordered pieces.

    All edits check positions and storage arithmetic before changing state.
    Retain O(1+original+additions+p) space. Independent copying has that
    same cost. Deleted bytes stay in their respective backing stores.
    """

    var _original: List[UInt8]
    var _added: List[UInt8]
    var _pieces: List[_Piece]

    def __init__(out self):
        """Create an empty document in O(1)."""
        self._original = List[UInt8]()
        self._added = List[UInt8]()
        self._pieces = List[_Piece]()

    def __init__(out self, values: List[UInt8]):
        """Copy the original bytes, possibly empty. O(n+1) time and storage."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[UInt8, _]):
        """Snapshot a borrowed range in O(n+1) time and space. Empty is valid.
        """
        self = Self()
        self._original.extend(values)
        _emit(self._pieces, False, 0, len(values))

    def __len__(self) -> Int:
        """Return the logical length, zero when empty, in O(1)."""
        return self._pieces[len(self._pieces) - 1].end if len(
            self._pieces
        ) else 0

    def original_size(self) -> Int:
        """Return the original byte count, possibly zero. O(1)."""
        return len(self._original)

    def added_size(self) -> Int:
        """Return all bytes ever inserted, possibly zero. O(1)."""
        return len(self._added)

    def piece_count(self) -> Int:
        """Return the number of current runs, zero when empty. O(1)."""
        return len(self._pieces)

    def _locate(self, i: Int) -> Int:
        if i == len(self):
            return len(self._pieces)

        def compare(p: _Piece) {i} -> Int:
            if p.end <= i:
                return -1
            if p.end - p.length > i:
                return 1
            return 0

        return Span(self._pieces).binary_search_by(compare).value()

    def get(self, i: Int) raises -> UInt8:
        """Copy one byte at 0 <= i < len(self) in O(log(p+1)) time."""
        if i < 0 or i >= len(self):
            raise Error("invalid piece table index")
        ref piece = self._pieces[self._locate(i)]
        var source = piece.offset + (i - (piece.end - piece.length))
        return self._added[source] if piece.added else self._original[source]

    def to_list(self) -> List[UInt8]:
        """Copy n live bytes, possibly empty, in O(n+1) time and space."""
        var result = List[UInt8](capacity=len(self))
        for p in self._pieces:
            var end = p.offset + p.length
            if p.added:
                result.extend(self._added[p.offset : end])
            else:
                result.extend(self._original[p.offset : end])
        return result^

    def replace(mut self, a: Int, b: Int, values: List[UInt8]) raises:
        """Replace [a,b) by a copy of k bytes as for Span. O(p+k+1) amortized.
        """
        self.replace(a, b, Span(values))

    def replace(mut self, a: Int, b: Int, values: ImmSpan[UInt8, _]) raises:
        """Copy k bytes in place of [a,b). Require 0 <= a <= b <= len(self).

        Empty replacement deletes. O(1+p+k) amortized, O(1+p+k+A)
        worst time and extra space if the A previous additions move.
        Reject unrepresentable source, output or descriptor sizes.
        """
        if a < 0 or b < a or b > len(self):
            raise Error("invalid piece table range")
        var k = len(values)
        if a == b and not k:
            return
        var added = len(self._added)
        if k > Int.max - added or k > Int.max - (len(self) - (b - a)):
            raise Error("piece table length overflow")
        var first = self._locate(a)
        var last = self._locate(b)
        var count = len(self._pieces)
        # One prefix fragment and one new run may be needed. The suffix
        # starting at b already includes a possible right fragment.
        var capacity = first + (count - last) + 2
        if capacity > Int.max // size_of[_Piece]():
            raise Error("piece table storage overflow")
        var next = List[_Piece](capacity=capacity)
        next.extend(self._pieces[:first])
        if first < count:
            ref p = self._pieces[first]
            _emit(next, p.added, p.offset, a - (p.end - p.length))
        _emit(next, True, added, k)
        for i in range(last, count):
            ref p = self._pieces[i]
            var skip = max(0, b - (p.end - p.length))
            _emit(next, p.added, p.offset + skip, p.length - skip)
        if (
            added + k > self._added.capacity()
            and self._added.capacity() > Int.max // 2
        ):
            self._added.reserve(Int.max)
        self._added.extend(values)
        self._pieces = next^

    def insert(mut self, i: Int, values: List[UInt8]) raises:
        """Copy k bytes at 0 <= i <= len(self). Allow empty. O(p+k+1) amortized.
        """
        self.replace(i, i, Span(values))

    def insert(mut self, i: Int, values: ImmSpan[UInt8, _]) raises:
        """Copy k bytes at 0 <= i <= len(self). Same limits and cost as replace.
        """
        self.replace(i, i, values)

    def erase(mut self, a: Int, b: Int) raises:
        """Remove [a,b). Require 0 <= a <= b <= len(self). Empty is a no-op.

        O(p+1) time and space. Retain all original and added bytes.
        """
        self.replace(a, b, List[UInt8]())
