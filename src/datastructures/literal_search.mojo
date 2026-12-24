"""Borrow a compiled byte pattern for lazy, disjoint matches or gaps."""

from std.collections import ImmSpan
from std.iter import IterableOwned, Iterator, StopIteration
from ._lane_search import _Equals, _find_lane
from .byte_split import ByteRange
from .boyer_moore import BoyerMoorePattern, _ShortMatches, _short


@fieldwise_init
struct _Literals[
    width: Int, split: Bool, o: ImmOrigin, p: ImmOrigin, q: ImmOrigin
](IterableOwned, Iterator, Movable):
    comptime Element = ByteRange
    comptime IteratorOwnedType = Self
    var _data: ImmSpan[UInt8, Self.o]
    var _plan: Pointer[BoyerMoorePattern, Self.p]
    # Borrow the interior too. Replacing the whole plan would invalidate
    # cached candidate starts even though its address had not changed.
    var _needle: ImmSpan[UInt8, Self.q]
    var _scan: _ShortMatches
    var _first: Int
    var _done: Bool

    def __iter__(var self) -> Self:
        return self^

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        if self._done:
            return 0, {0}
        var m = len(self._needle)
        var upper = (len(self._data) - self._first) // m if m else 0
        comptime if Self.split:
            if upper == Int.max:
                return 1, None
            return 1, {upper + 1}
        return 0, {upper}

    @inline(.always)
    def __next__(mut self) raises StopIteration -> ByteRange:
        if self._done:
            raise StopIteration()
        var start = self._first
        ref plan = self._plan[]
        var m = len(self._needle)
        if m > 0 and m <= len(self._data) - start:
            var found: Optional[Int] = None
            if m == 1:
                var b = self._needle[0]
                var hit = start
                if self._data[start] != b:
                    hit += _find_lane[Self.width, True](
                        self._data[start:], _Equals[.uint8](b)
                    )
                if hit < len(self._data):
                    found = hit
            elif _short[Self.width](m):
                found = self._scan.next[Self.width](
                    self._data, self._needle, start
                )
            else:
                found = plan.find_first[Self.width](self._data, start)
            if case .some(hit) = found:
                self._first = hit + m
                comptime if Self.split:
                    return ByteRange(start, hit)
                else:
                    return ByteRange(hit, self._first)
        self._done = True
        comptime if Self.split:
            return ByteRange(start, len(self._data))
        else:
            raise StopIteration()


def _literals[
    o: ImmOrigin, p: ImmOrigin, //, width: Int, split: Bool
](data: ImmSpan[UInt8, o], ref[p] pattern: BoyerMoorePattern) -> _Literals[
    width, split, o, p, origin_of(pattern._forward._pattern[0])
]:
    comptime assert width in (1, 8, 16, 32, 64), "invalid literal width"
    return {
        data,
        Pointer(to=pattern),
        ImmSpan(pattern._forward._pattern),
        _ShortMatches(0, 0),
        0,
        False,
    }


def literal_matches[
    o: ImmOrigin, p: ImmOrigin, //, width: Int = 1
](data: ImmSpan[UInt8, o], ref[p] pattern: BoyerMoorePattern) -> _Literals[
    width, False, o, p, origin_of(pattern._forward._pattern[0])
]:
    """Yield disjoint byte ranges from left to right with no allocation.

    Borrow data and pattern until the iterator dies. No mutation.
    Empty data or pattern yields no matches. Each ByteRange owns
    offsets in the original data. Use width 1, 8, 16, 32 or 64.
    O(1) setup and state. A pull can search the whole remaining
    input. A complete traversal costs O(n+1) after preprocessing.
    """
    return _literals[width, False](data, pattern)


def split_literal[
    o: ImmOrigin, p: ImmOrigin, //, width: Int = 1
](data: ImmSpan[UInt8, o], ref[p] pattern: BoyerMoorePattern) -> _Literals[
    width, True, o, p, origin_of(pattern._forward._pattern[0])
]:
    """Yield byte ranges between literal_matches, keeping empty fields.

    Include the final field exactly once. An empty literal yields the
    whole input, and empty input gives one empty range. Borrow both
    owners unchanged until the iterator dies. No allocation. O(1)
    setup and state, O(n+1) work over a full traversal after pattern
    preprocessing. A pull may search the whole remaining input.
    """
    return _literals[width, True](data, pattern)
