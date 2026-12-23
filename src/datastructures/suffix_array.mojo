"""Byte suffix ordering by stable rank doubling. See docs/blue1/suffix_array.md."""

from std.collections import ImmSpan
from std.sys import size_of


def _rank(ranks: List[Int], i: Int) -> Int:
    # Positive internal ranks leave zero below every byte, including NUL.
    return ranks[i] if i < len(ranks) else 0


def _pass(
    source: List[Int],
    ranks: List[Int],
    offset: Int,
    classes: Int,
    mut counts: List[Int],
    mut dest: List[Int],
):
    for i in range(classes + 1):
        counts[i] = 0
    for p in source:
        counts[_rank(ranks, p + offset)] += 1
    var next = 0
    for i in range(classes + 1):
        var n = counts[i]
        counts[i] = next
        next += n
    # Forward scatter preserves the earlier pass on the secondary rank.
    for p in source:
        var key = _rank(ranks, p + offset)
        dest[counts[key]] = p
        counts[key] += 1


def _order(text: List[UInt8], mut positions: List[Int], mut ranks: List[Int]):
    var n = len(text)
    for i in range(n):
        positions[i] = i
        ranks[i] = Int(text[i]) + 1
    if n > 1:
        var scratch = List[Int](length=n, fill=0)
        var counts = List[Int](length=max(257, n + 1), fill=0)
        var classes = 256
        var width = 1
        while width < n:
            _pass(positions, ranks, width, classes, counts, scratch)
            _pass(scratch, ranks, 0, classes, counts, positions)
            # The secondary order is now dead. Reuse its array for ranks.
            classes = 1
            scratch[positions[0]] = classes
            for i in range(1, n):
                var a = positions[i - 1]
                var b = positions[i]
                if ranks[a] != ranks[b] or _rank(ranks, a + width) != _rank(
                    ranks, b + width
                ):
                    classes += 1
                scratch[b] = classes
            if classes == n:
                break
            swap(scratch, ranks)
            width *= 2

    for r in range(n):
        ranks[positions[r]] = r


struct SuffixArray(Copyable, Movable, Sized):
    """Own a byte snapshot and both permutations of its nonempty suffixes.

    Order unsigned bytes, shorter prefix first. Copy and retained space
    O(n+1). Finish view borrows before moving, replacing or destroying self.
    """

    var _text: List[UInt8]
    var _positions: List[Int]
    var _ranks: List[Int]

    def __init__(out self, text: List[UInt8]) raises:
        """Snapshot live bytes, including empty, as for Span. O(1+n log(n+1)).
        """
        self = Self(Span(text))

    def __init__(out self, text: ImmSpan[UInt8, _]) raises:
        """Build from arbitrary bytes. Empty gives no suffixes.

        Worst-case O(1+n log(n+1)) time and O(n+1) temporary space.
        Require n+1 representable Int slots. No input borrow escapes.
        """
        var n = len(text)
        if n >= Int.max // size_of[Int]():
            raise Error("suffix index storage overflow")
        self._text = List[UInt8](capacity=n)
        self._text.extend(text)
        self._positions = List[Int](length=n, fill=0)
        self._ranks = List[Int](length=n, fill=0)
        _order(self._text, self._positions, self._ranks)

    def __len__(self) -> Int:
        """Return the number of indexed bytes, zero for empty, in O(1)."""
        return len(self._text)

    def text(self) -> type_of(Span(self._text)):
        """Borrow all text bytes, possibly empty, in O(1)."""
        return Span(self._text)

    def positions(self) -> type_of(Span(self._positions)):
        """Borrow offsets in suffix order, possibly empty, in O(1)."""
        return Span(self._positions)

    def ranks(self) -> type_of(Span(self._ranks)):
        """Borrow inverse ranks in text order, possibly empty, in O(1)."""
        return Span(self._ranks)

    def suffix_at(self, rank: Int) raises -> Int:
        """Copy the suffix position at 0 <= rank < n in O(1)."""
        if rank < 0 or rank >= len(self):
            raise Error("invalid suffix rank")
        return self._positions[rank]

    def rank_of(self, i: Int) raises -> Int:
        """Copy the rank at byte offset 0 <= i < n in O(1)."""
        if i < 0 or i >= len(self):
            raise Error("invalid suffix position")
        return self._ranks[i]
