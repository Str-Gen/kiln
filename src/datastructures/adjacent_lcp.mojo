"""Linear common prefixes of neighboring suffixes. See docs/blue1/adjacent_lcp.md."""

from std.collections import ImmSpan
from std.sys import size_of
from .suffix_array import SuffixArray


def _compute(
    text: ImmSpan[UInt8, _], positions: ImmSpan[Int, _], ranks: ImmSpan[Int, _]
) -> List[Int]:
    var n = len(text)
    var lengths = List[Int](length=n, fill=0)
    var k = 0
    for i in range(n):
        var r = ranks[i]
        if r == 0:
            k = 0
            continue
        var j = positions[r - 1]
        # Removing the first matching byte leaves a lower bound for
        # the next suffix and its (possibly closer) predecessor.
        while k < n - i and k < n - j and text[i + k] == text[j + k]:
            k += 1
        lengths[r] = k
        if k:
            k -= 1
    return lengths^


def adjacent_lcp(index: SuffixArray) -> List[Int]:
    """Own lengths in rank order, zero first, then match with predecessor.

    Borrow a constructed index. O(n+1) time, constant scratch beyond
    the result, empty result for empty input.
    """
    return _compute(index.text(), index.positions(), index.ranks())


def adjacent_lcp(
    text: ImmSpan[UInt8, _], positions: ImmSpan[Int, _]
) raises -> List[Int]:
    """Check a proposed order and return owned adjacent prefix lengths.

    Borrow both views. Reject length, range, uniqueness, allocation-size
    or order errors. Empty views give an empty list. O(n+1) time and space.
    """
    var n = len(text)
    if n != len(positions) or n > Int.max // size_of[Int]():
        raise Error("invalid suffix array length")
    var ranks = List[Int](length=n, fill=-1)
    for r in range(n):
        var i = positions[r]
        if i < 0 or i >= n or ranks[i] != -1:
            raise Error("invalid suffix permutation")
        ranks[i] = r
    for r in range(1, n):
        var i = positions[r - 1]
        var j = positions[r]
        if text[i] > text[j]:
            raise Error("suffix order violates leading bytes")
        if text[i] == text[j]:
            if j + 1 == n or (i + 1 < n and ranks[i + 1] >= ranks[j + 1]):
                raise Error("suffix order violates tail ranks")
    return _compute(text, positions, Span(ranks))


def adjacent_lcp(text: List[UInt8], positions: List[Int]) raises -> List[Int]:
    """Check borrowed lists as for spans. O(n+1) including empty lists."""
    return adjacent_lcp(Span(text), Span(positions))
