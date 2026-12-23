"""Indexed byte-prefix search. See docs/blue1/suffix_range.md."""

from std.collections import ImmSpan
from .suffix_array import SuffixArray


def _compare(
    text: ImmSpan[UInt8, _], i: Int, pattern: ImmSpan[UInt8, _]
) -> Int:
    for j in range(min(len(text) - i, len(pattern))):
        if text[i + j] != pattern[j]:
            return Int(text[i + j]) - Int(pattern[j])
    return -1 if len(text) - i < len(pattern) else 0


def _bound[
    upper: Bool
](index: SuffixArray, pattern: ImmSpan[UInt8, _], var lo: Int) -> Int:
    var hi = len(index)
    while lo < hi:
        var mid = lo + (hi - lo) // 2
        var c = _compare(index.text(), index.positions()[mid], pattern)
        if c < 0 or (upper and c == 0):
            lo = mid + 1
        else:
            hi = mid
    return lo


def suffix_range(
    index: SuffixArray, pattern: ImmSpan[UInt8, _]
) -> Tuple[Int, Int]:
    """Return [lo,hi) ranks with this prefix or equal insertion bounds.

    The empty pattern covers all n indexed suffixes. Empty text yields
    (0,0). Borrow inputs. O(1+(m+1) log(n+1)) time for m pattern bytes
    and O(1) scratch.
    """
    if not len(pattern):
        return 0, len(index)
    var lo = _bound[False](index, pattern, 0)
    return lo, _bound[True](index, pattern, lo)


def suffix_range(index: SuffixArray, pattern: List[UInt8]) -> Tuple[Int, Int]:
    """Borrow a List as for Span. Same half-open ranks, cost and empty policy.
    """
    return suffix_range(index, Span(pattern))


def suffix_occurrences(
    index: SuffixArray, pattern: ImmSpan[UInt8, _]
) -> List[Int]:
    """Own overlapping starts in suffix order, [] for misses.

    Empty pattern instead yields all boundaries 0 through n in text order.
    Borrow both inputs. O(k+1) additional time and storage beyond
    suffix_range for k output positions.
    """
    if not len(pattern):
        return List[Int](length=len(index) + 1, fill_with=lambda i: i)
    var lo, hi = suffix_range(index, pattern)
    var offsets = List[Int](capacity=hi - lo)
    offsets.extend(index.positions()[lo:hi])
    return offsets^


def suffix_occurrences(index: SuffixArray, pattern: List[UInt8]) -> List[Int]:
    """Borrow a List as for Span. Same owned offsets, cost and empty policy."""
    return suffix_occurrences(index, Span(pattern))
