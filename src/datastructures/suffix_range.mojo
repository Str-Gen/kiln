"""Indexed byte-prefix search. See docs/blue1/suffix_range.md."""

from std.collections import ImmSpan, Span
from .adjacent_lcp import adjacent_lcp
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
    and O(1) scratch. SuffixSearchIndex needs only O(1+m+log(n+1)).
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


def _interval_prefixes(
    lengths: List[Int],
    lo: Int,
    hi: Int,
    mut left: List[Int],
    mut right: List[Int],
) -> Int:
    # Common prefix of ranks lo and hi, the minimum over (lo, hi]. The
    # borders -1 and n share nothing. Fill every midpoint in between.
    if hi - lo == 1:
        return lengths[hi] if lo >= 0 and hi < len(lengths) else 0
    var mid = lo + (hi - lo) // 2
    left[mid] = _interval_prefixes(lengths, lo, mid, left, right)
    right[mid] = _interval_prefixes(lengths, mid, hi, left, right)
    return min(left[mid], right[mid])


struct SuffixSearchIndex(Copyable, Movable, Sized):
    """Own a suffix array and the prefix lengths that speed up its search.

    Manber and Myers's search. Binary search over n suffixes visits a fixed
    tree of rank intervals. Two lengths per midpoint give its common
    prefixes with both ends of its interval, so no pattern byte is matched
    twice. Retain O(n+1) space beyond the suffix array. O(n+1) copy.
    """

    var _index: SuffixArray
    var _left: List[Int]
    var _right: List[Int]

    def __init__(out self, var index: SuffixArray):
        """Take over an index and derive its search tree.

        O(n+1) worst-case time and space, O(log(n+1)) recursion depth.
        """
        var n = len(index)
        self._left = List[Int](length=n, fill=0)
        self._right = List[Int](length=n, fill=0)
        if n:
            _ = _interval_prefixes(
                adjacent_lcp(index), -1, n, self._left, self._right
            )
        self._index = index^

    def __len__(self) -> Int:
        """Return the number of indexed bytes in O(1)."""
        return len(self._index)

    def index(self) -> ref[self._index] SuffixArray:
        """Borrow the suffix array in O(1)."""
        return self._index

    def _bound[upper: Bool](self, pattern: ImmSpan[UInt8, _]) -> Int:
        # Ranks up to lo precede the bound and those from hi do not. Each
        # border suffix matches its counted number of pattern bytes. Those
        # never fall below the larger one, which every comparison extends.
        var text = self._index.text()
        var positions = self._index.positions()
        var lo = -1
        var hi = len(self)
        var low_match = 0
        var high_match = 0
        while hi - lo > 1:
            var mid = lo + (hi - lo) // 2
            var from_low = low_match >= high_match
            var matched = max(low_match, high_match)
            var shared = self._left[mid] if from_low else self._right[mid]
            var precedes: Bool
            if shared > matched:
                # Like the border, up to and including its first mismatch.
                precedes = from_low
            elif shared < matched:
                # The border agrees with the pattern where mid departs.
                precedes = not from_low
                matched = shared
            else:
                var i = positions[mid]
                while (
                    matched < len(pattern)
                    and i + matched < len(text)
                    and text[i + matched] == pattern[matched]
                ):
                    matched += 1
                if matched == len(pattern):
                    precedes = upper
                else:
                    precedes = (
                        i + matched == len(text)
                        or text[i + matched] < pattern[matched]
                    )
            if precedes:
                lo = mid
                low_match = matched
            else:
                hi = mid
                high_match = matched
        return hi


def suffix_range(
    index: SuffixSearchIndex, pattern: ImmSpan[UInt8, _]
) -> Tuple[Int, Int]:
    """Return the same ranks as for a plain SuffixArray, but faster.

    Borrow inputs. O(1+m+log(n+1)) worst-case time for m pattern bytes and
    O(1) scratch.
    """
    if not len(pattern):
        return 0, len(index)
    return index._bound[False](pattern), index._bound[True](pattern)


def suffix_range(
    index: SuffixSearchIndex, pattern: List[UInt8]
) -> Tuple[Int, Int]:
    """Borrow a List as for Span. Same ranks, cost and empty policy."""
    return suffix_range(index, Span(pattern))


def suffix_occurrences(
    index: SuffixSearchIndex, pattern: ImmSpan[UInt8, _]
) -> List[Int]:
    """Own the same starts in the same order as for a plain SuffixArray.

    O(k+1) additional time and storage beyond suffix_range for k results.
    """
    if not len(pattern):
        return suffix_occurrences(index.index(), pattern)
    var lo, hi = suffix_range(index, pattern)
    var offsets = List[Int](capacity=hi - lo)
    offsets.extend(index.index().positions()[lo:hi])
    return offsets^


def suffix_occurrences(
    index: SuffixSearchIndex, pattern: List[UInt8]
) -> List[Int]:
    """Borrow a List as for Span. Same owned offsets, cost and empty policy."""
    return suffix_occurrences(index, Span(pattern))
