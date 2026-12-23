"""Borrowed two-field prefix windows. See docs/blue1/lexicographic_index.md."""

from .flat_map import FlatMap
from .ordered_map import MapEntry


@fieldwise_init
struct CompositeKey[
    A: Comparable & Copyable & Deinitable, B: Comparable & Copyable & Deinitable
](Comparable, Copyable, Movable):
    """Own two fields. Order by first, breaking ordering ties by second."""

    var first: Self.A
    var second: Self.B

    def __lt__(self, other: Self) -> Bool:
        if self.first < other.first:
            return True
        if other.first < self.first:
            return False
        return self.second < other.second

    def __eq__(self, other: Self) -> Bool:
        return self.first == other.first and self.second == other.second


def _partition[
    A: Comparable & Copyable & Deinitable,
    B: Comparable & Copyable & Deinitable,
    V: Copyable & Deinitable,
    //,
    upper: Bool,
](index: FlatMap[CompositeKey[A, B], V], first: A, bound: Optional[B]) -> Int:
    var rows = index.entries_view()
    var lo = 0
    var hi = len(rows)
    while lo < hi:
        var mid = lo + (hi - lo) // 2
        ref key = rows[mid].key
        var before = key.first < first
        if not before and not (first < key.first):
            # A missing endpoint is outside the entire equivalent group.
            before = key.second < bound.value() if bound else upper
        if before:
            lo = mid + 1
        else:
            hi = mid
    return lo


def prefix_window[
    A: Comparable & Copyable & Deinitable,
    B: Comparable & Copyable & Deinitable,
    V: Copyable & Deinitable,
](
    index: FlatMap[CompositeKey[A, B], V],
    first: A,
    lower: Optional[B] = None,
    upper: Optional[B] = None,
) raises -> Span[MapEntry[CompositeKey[A, B], V], origin_of(index._entries[0])]:
    """Borrow rows at first with second in [lower, upper), in key order.

    Missing endpoints are open. Reject reversed bounds. Missing matches
    give an empty span. O(log(n+2)) to locate, O(hits) to visit, O(1)
    scratch. End the view before changing, moving or destroying index.
    """
    if Bool(lower) and Bool(upper) and upper.value() < lower.value():
        raise Error("reversed prefix window")
    var lo = _partition[False](index, first, lower)
    var hi = _partition[True](index, first, upper)
    return index.entries_view()[lo:hi]
