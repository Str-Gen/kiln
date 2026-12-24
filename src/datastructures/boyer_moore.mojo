"""Owned Boyer–Moore search with both shifts and a linear work bound."""

from std.bit import count_leading_zeros, count_trailing_zeros
from std.collections import ImmSpan
from .kmp import KMPPattern
from ._byte_mask import _byte_mask


@fieldwise_init
struct _ShortMatches:
    """Cursor over candidate starts of a nonempty pattern up to eight bytes."""

    var pos: Int
    var pending: UInt64

    @inline(.always)
    def next[
        width: Int
    ](
        mut self,
        data: ImmSpan[UInt8, _],
        needle: ImmSpan[UInt8, _],
        minimum: Int,
    ) -> Optional[Int]:
        var m = len(needle)
        var last = len(data) - m
        comptime if width > 1:
            while True:
                while self.pending:
                    var hit = (
                        self.pos
                        - width
                        + Int(count_trailing_zeros(self.pending))
                    )
                    self.pending &= self.pending - 1
                    if hit >= minimum:
                        return hit
                self.pos = max(minimum, self.pos)
                if self.pos > last - (width - 1):
                    break
                # SAFETY: all width starts have a complete candidate.
                # Every shifted load through offset m-1 lies within data.
                var src = data.unsafe_ptr()
                var end = src.unsafe_load[width=width](self.pos + m - 1)
                var mask = end.eq(needle[m - 1])
                if mask.reduce_or():
                    for j in range(m - 1):
                        var x = src.unsafe_load[width=width](self.pos + j)
                        mask &= x.eq(needle[j])
                    self.pending = _byte_mask(mask)
                self.pos += width
        self.pos = max(minimum, self.pos)
        while self.pos <= last:
            var i = self.pos
            self.pos += 1
            if data[i + m - 1] == needle[m - 1]:
                var j = 0
                while j < m - 1 and data[i + j] == needle[j]:
                    j += 1
                if j == m - 1:
                    return i
        return None


@inline(.always)
def _short[width: Int](m: Int) -> Bool:
    # Bound the number of shifted loads independently of the input length.
    return m <= 8 if width > 1 else m == 1


struct BoyerMoorePattern(Copyable, Movable, Sized):
    """Reusable byte pattern with bad-character and good-suffix shifts.

    Keep a forward KMP table for the period and worst-case fallback.
    Independent copies take O(m+256) work and space for m bytes.
    Searches borrow without mutation, allocation of pattern scratch or
    invalidation. All offsets are bytes, including in UTF-8 input.
    """

    var _forward: KMPPattern[UInt8]
    var _last: Array[Int, 256]
    var _good: List[Int]

    def __init__(out self, pattern: ImmSpan[UInt8, _]):
        """Copy and compile m bytes in O(m+256) work and space. Empty is valid.
        """
        var m = len(pattern)
        self._forward = KMPPattern[UInt8](pattern)
        self._last = Array[Int, 256](fill=-1)
        var reversed_bytes = List[UInt8](capacity=m)
        for i in range(m):
            self._last[Int(pattern[i])] = i
            reversed_bytes.append(pattern[m - 1 - i])
        var period = m - self._forward._prefix[m - 1] if m else 0
        self._good = List[Int](length=m, fill=period)
        if m > 1:
            var reverse = KMPPattern[UInt8](reversed_bytes)
            for i in range(m):
                # The border of this reversed prefix is a suffix
                # occurrence ending i+1-border positions earlier.
                var border = reverse._prefix[i]
                var j = m - 1 - border
                self._good[j] = min(self._good[j], i + 1 - border)

    def __init__(out self, pattern: StringSpan):
        """Own the UTF-8 bytes with the same contract as byte construction."""
        self = Self(pattern.as_bytes())

    def __len__(self) -> Int:
        """Return the number of pattern bytes in O(1)."""
        return len(self._forward)

    @inline(.always)
    def _mismatch[
        width: Int
    ](self, data: ImmSpan[UInt8, _], i: Int, mut credit: Int) -> Int:
        var end = len(self)
        # Most skips need only the last byte.
        end -= 1
        credit -= 1
        if data[i + end] != self._forward._pattern[end]:
            return end
        comptime if width > 1:
            if len(self) >= width:
                while end > 0:
                    var begin = max(0, end - width)
                    credit -= end - begin
                    # SAFETY: [begin,begin+width) fits in a complete pattern
                    # and candidate. An overlapping prefix block rechecks
                    # only known equal bytes. Loads need byte alignment.
                    var a = data.unsafe_ptr().unsafe_load[width=width](
                        i + begin
                    )
                    var b = self._forward._pattern.unsafe_ptr().unsafe_load[
                        width=width
                    ](begin)
                    var diff = _byte_mask(a.ne(b))
                    if diff:
                        return begin + (63 - Int(count_leading_zeros(diff)))
                    end = begin
                return -1
        while end > 0:
            end -= 1
            credit -= 1
            if data[i + end] != self._forward._pattern[end]:
                return end
        return -1

    def _search[
        width: Int, collect: Bool
    ](
        self,
        data: ImmSpan[UInt8, _],
        start: Int,
        mut hits: List[Int],
        mut fallback: Int,
    ) -> Optional[Int]:
        comptime assert width in (
            1,
            8,
            16,
            32,
            64,
        ), "Boyer-Moore width must be 1, 8, 16, 32 or 64"
        var n = len(data)
        var m = len(self)
        if start < 0 or start > n or m > n - start:
            return None
        if not m:
            comptime if collect:
                for i in range(start, n):
                    hits.append(i)
                hits.append(n)
            return start
        if _short[width](m):
            var scan = _ShortMatches(start, 0)
            while True:
                var pos = scan.next[width](
                    data, Span(self._forward._pattern), start
                )
                comptime if collect:
                    if case .some(hit) = pos:
                        hits.append(hit)
                    else:
                        return None
                else:
                    return pos
        var i = start
        # Spend one unit per newly compared position and restore at
        # most one per skipped position. A successful shift cannot pass n.
        var credit = m
        while i <= n - m:
            var j = self._mismatch[width](data, i, credit)
            var shift: Int
            if j < 0:
                comptime if collect:
                    hits.append(i)
                    shift = m - self._forward._prefix[m - 1]
                else:
                    return i
            else:
                var bad = j - self._last[Int(data[i + j])]
                shift = max(bad, self._good[j])
            i += shift
            if i > n - m:
                break
            # m + shift <= n here as the next full window exists.
            credit = min(m, credit + shift)
            if credit < 0:
                fallback = i
                var matched = 0
                for pos in range(i, n):
                    matched = self._forward._advance(matched, data[pos])
                    if matched == m:
                        comptime if collect:
                            hits.append(pos + 1 - m)
                            matched = self._forward._prefix[m - 1]
                        else:
                            return pos + 1 - m
                break
        return None

    def find_first[
        width: Int = 1
    ](self, data: ImmSpan[UInt8, _], start: Int = 0) -> Optional[Int]:
        """Return the first match at or after start, or None.

        An empty pattern matches at start. Outside [0,n] start gives None.
        O(n-start+m+1) worst-case work on valid starts and O(1) scratch,
        with width 1, 8, 16, 32 or 64. No mutation or retained borrow.
        """
        var hits = List[Int]()
        var fallback = -1
        return self._search[width, False](data, start, hits, fallback)

    def find_first[
        width: Int = 1
    ](self, data: StringSpan, start: Int = 0) -> Optional[Int]:
        """Search UTF-8 bytes with the same rules as the span overload."""
        return self.find_first[width](data.as_bytes(), start)

    def find_all[
        width: Int = 1
    ](self, data: ImmSpan[UInt8, _], start: Int = 0) -> List[Int]:
        """Return owned ascending offsets at or after start, including overlaps.

        Empty patterns match every boundary through n. Invalid starts and
        absent patterns give an empty list. No mutation or retained borrow.
        O(n-start+m+k+1) worst-case work on valid starts, O(k) output and
        O(1) scratch for k hits. Use widths 1, 8, 16, 32 or 64.
        """
        var hits = List[Int]()
        var fallback = -1
        _ = self._search[width, True](data, start, hits, fallback)
        return hits^

    def find_all[
        width: Int = 1
    ](self, data: StringSpan, start: Int = 0) -> List[Int]:
        """Search UTF-8 bytes with the same rules as the span overload."""
        return self.find_all[width](data.as_bytes(), start)
