"""Deterministic longest repeated byte string. See docs/blue1/longest_repeated.md."""

from .suffix_array import SuffixArray
from .adjacent_lcp import adjacent_lcp


@fieldwise_init
struct RepeatedSubstring(ImplicitlyCopyable):
    """Own two increasing byte offsets and a common positive length.

    Offsets describe the indexed bytes, with overlap permitted. O(1)
    storage and copy. No borrow of the index or underlying text.
    """

    var first: Int
    var second: Int
    var length: Int


def longest_repeated(index: SuffixArray) -> Optional[RepeatedSubstring]:
    """Find a longest nonempty substring occurring at least twice.

    Choose the lexicographically least byte string on ties, then its
    earliest two starts. Allow overlap. None for empty or all distinct
    bytes. Borrow the index. O(n+1) worst-case time and scratch space.
    """
    var lengths = adjacent_lcp(index)
    var best = 0
    var start = 0
    for r in range(1, len(lengths)):
        if lengths[r] > best:
            best = lengths[r]
            start = r - 1
    if not best:
        return None
    var pos = index.positions()
    var first = pos[start]
    var second = len(index)
    var r = start + 1
    # The first maximum begins a whole interval sharing this prefix.
    while r < len(lengths) and lengths[r] == best:
        var p = pos[r]
        if p < first:
            second = first
            first = p
        elif p < second:
            second = p
        r += 1
    return RepeatedSubstring(first, second, best)
