"""Byte suffix ordering by induced sorting. See docs/blue1/suffix_array.md."""

from std.collections import ImmSpan, Span
from std.sys import size_of


def _starts_run(descending: List[Bool], i: Int) -> Bool:
    # A leftmost ascending position: S-type with an L-type predecessor.
    return i > 0 and not descending[i] and descending[i - 1]


def _induce[
    dtype: DType, //
](
    text: ImmSpan[Scalar[dtype], _],
    descending: List[Bool],
    starts: ImmSpan[Int, _],
    seeds: List[Int],
    mut order: List[Int],
):
    # Bucket c occupies [starts[c], starts[c+1]). Put the seeds at bucket
    # ends in order, then place L-type suffixes from the left and S-type
    # suffixes from the right, each found through its successor.
    var n = len(text)
    for i in range(n):
        order[i] = -1
    var cursor = List[Int](capacity=len(starts))
    cursor.extend(starts[1:])
    for k in range(len(seeds) - 1, -1, -1):
        var c = Int(text[seeds[k]])
        cursor[c] -= 1
        order[cursor[c]] = seeds[k]
    for c in range(len(starts) - 1):
        cursor[c] = starts[c]
    # The empty suffix precedes all others and induces the last one.
    var last = Int(text[n - 1])
    order[cursor[last]] = n - 1
    cursor[last] += 1
    for i in range(n):
        var p = order[i] - 1
        if p >= 0 and descending[p]:
            var c = Int(text[p])
            order[cursor[c]] = p
            cursor[c] += 1
    for c in range(len(starts) - 1):
        cursor[c] = starts[c + 1]
    for i in range(n - 1, -1, -1):
        var p = order[i] - 1
        if p >= 0 and not descending[p]:
            var c = Int(text[p])
            cursor[c] -= 1
            order[cursor[c]] = p


def _order[
    dtype: DType, //
](text: ImmSpan[Scalar[dtype], _], classes: Int, mut order: List[Int]):
    # Sort all suffixes of nonempty text over symbols [0, classes).
    var n = len(text)
    # L-type suffixes exceed their successor. The last one does since the
    # empty suffix is smallest. The others are S-type.
    var descending = List[Bool](length=n, fill=True)
    for i in range(n - 2, -1, -1):
        descending[i] = text[i] > text[i + 1] or (
            text[i] == text[i + 1] and descending[i + 1]
        )
    var starts = List[Int](length=classes + 1, fill=0)
    for symbol in text:
        starts[Int(symbol) + 1] += 1
    for c in range(classes):
        starts[c + 1] += starts[c]
    var seeds = List[Int]()
    for i in range(1, n):
        if _starts_run(descending, i):
            seeds.append(i)
    # Any seed order sorts the blocks between consecutive seeds.
    _induce(text, descending, Span(starts), seeds, order)
    var count = len(seeds)
    if count < 2:
        return
    # Seeds are at least two apart, so half their offset is a unique slot.
    var slots = List[Int](length=n // 2 + 1, fill=0)
    for k in range(count):
        slots[seeds[k] // 2] = k
    var names = List[Int64](length=count, fill=0)
    var name = 0
    var previous = -1
    for i in range(n):
        var p = order[i]
        if not _starts_run(descending, p):
            continue
        var k = slots[p // 2]
        if previous >= 0:
            # Blocks include the first symbol of the next one. The final
            # block ends with the text and equals no other.
            var j = slots[previous // 2]
            var same = k + 1 < count and j + 1 < count
            if same:
                var size = seeds[k + 1] - p
                same = size == seeds[j + 1] - previous
                var d = 0
                while same and d <= size:
                    same = text[p + d] == text[previous + d]
                    d += 1
            name += Int(not same)
        names[k] = Int64(name)
        previous = p
    if name + 1 < count:
        # At most n/2 names. Their suffixes sort like the seeds.
        var ranked = List[Int](length=count, fill=0)
        _order(Span(names).as_imm(), name + 1, ranked)
        for k in range(count):
            ranked[k] = seeds[ranked[k]]
        seeds = ranked^
    else:
        var sorted_seeds = List[Int](length=count, fill=0)
        for k in range(count):
            sorted_seeds[Int(names[k])] = seeds[k]
        seeds = sorted_seeds^
    _induce(text, descending, Span(starts), seeds, order)


struct SuffixArray(Copyable, Movable, Sized):
    """Own a byte snapshot and both permutations of its nonempty suffixes.

    Order unsigned bytes, shorter prefix first. Copy and retained space
    O(n+1). Finish view borrows before moving, replacing or destroying self.
    """

    var _text: List[UInt8]
    var _positions: List[Int]
    var _ranks: List[Int]

    def __init__(out self, text: List[UInt8]) raises:
        """Snapshot live bytes, including empty, as for Span. O(n+1)."""
        self = Self(Span(text))

    def __init__(out self, text: ImmSpan[UInt8, _]) raises:
        """Build from arbitrary bytes. Empty gives no suffixes.

        Worst-case O(n+1) time and temporary space, O(log(n+1)) recursion.
        Require n+1 representable Int slots. No input borrow escapes.
        """
        var n = len(text)
        if n >= Int.max // size_of[Int]():
            raise Error("suffix index storage overflow")
        self._text = List[UInt8](capacity=n)
        self._text.extend(text)
        self._positions = List[Int](length=n, fill=0)
        self._ranks = List[Int](length=n, fill=0)
        if n:
            _order(Span(self._text).as_imm(), 256, self._positions)
        for r in range(n):
            self._ranks[self._positions[r]] = r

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
