"""Joining, identity-absorbing interval maps; see docs/interval-algebra.md."""
from ._interval_segments import IntervalValuePolicy, _SegmentTree
from .interval_set import IntervalRange, IntervalSet, _check_interval


struct IntIntervalSum(IntervalValuePolicy):
    """Sum with zero identity; require representable intermediate Int sums."""

    comptime Value = Int

    @staticmethod
    def identity() -> Int:
        return 0

    @staticmethod
    def combine(existing: Int, incoming: Int) -> Int:
        return existing + incoming


@fieldwise_init
struct IntervalMapEntry[
    T: Copyable & Deinitable & Comparable, V: Copyable & Deinitable
](Copyable, Movable):
    """Owned half-open segment [low,high) and its constant value."""

    var low: Self.T
    var high: Self.T
    var value: Self.V


struct IntervalMap[
    T: Copyable & Deinitable & Comparable,
    P: IntervalValuePolicy = IntIntervalSum,
    join_adjacent: Bool = True,
](Copyable, Movable, Sized):
    """Canonical piecewise values on half-open intervals, identity elsewhere.

    Store disjoint segments. By default join equal touching neighbors.
    Endpoints require a stable total order, with no arithmetic needed. len
    counts segments, not covered points. Segments live in a red-black tree.
    O(s+1) storage/copy/destruction, O(1) move; bounds exclude endpoint/value/
    policy costs. In edit bounds, k counts stored segments that meet or touch
    the edited range. Inputs are borrowed and returned values/snapshots
    independent. No references or iterators escape.
    """

    var _segments: _SegmentTree[Self.T, Self.P, Self.join_adjacent]

    def __init__(out self):
        """Construct empty in O(1), with identity at every point."""
        self._segments = _SegmentTree[Self.T, Self.P, Self.join_adjacent]()

    def __len__(self) -> Int:
        """Return canonical nonidentity segment count in O(1)."""
        return len(self._segments)

    def add(mut self, low: Self.T, high: Self.T, value: Self.P.Value) raises:
        """Combine existing then incoming value over [low,high).

        Fill gaps with value; absorb identity results; join equal neighbors by default.
        Empty or identity additions do nothing. Reversed raises before mutation.
        O(log(s+1) + k) time, O(k+1) temporary space; all arguments borrowed.
        """
        _check_interval(low, high)
        if low < high and not value == Self.P.identity():
            self._segments.rewrite[0](low, high, value)

    def assign(mut self, low: Self.T, high: Self.T, value: Self.P.Value) raises:
        """Replace values in [low,high), O(log(s+1) + k), O(k+1) temporary space.

        Identity assignment erases coverage. Empty is a no-op; reversed raises
        before mutation. Borrow arguments and preserve values outside the range.
        """
        _check_interval(low, high)
        if low < high:
            self._segments.rewrite[1](low, high, value)

    def erase(mut self, low: Self.T, high: Self.T) raises:
        """Set range to identity, O(log(s+1) + k), O(k+1) space; may split.

        Empty is a no-op; reversed raises before mutation. This erases domain
        coverage, not arithmetic subtraction of values.
        """
        _check_interval(low, high)
        if low < high:
            self._segments.rewrite[2](low, high, Self.P.identity())

    def contains(self, point: Self.T) -> Bool:
        """O(log(s+1)) membership in nonidentity support; empty False."""
        return Bool(self._segments.find(point))

    def get(self, point: Self.T) -> Self.P.Value:
        """O(log(s+1)) independent value copy, or identity outside support."""
        var found = self._segments.find(point)
        if not found:
            return Self.P.identity()
        return self._segments.at(found).value.copy()

    def segments(self) -> List[IntervalMapEntry[Self.T, Self.P.Value]]:
        """O(s+1) independent ascending snapshot; empty returns empty."""
        var result = List[IntervalMapEntry[Self.T, Self.P.Value]](
            capacity=len(self)
        )
        var link = self._segments.first()
        while link:
            ref item = self._segments.at(link)
            result.append(
                IntervalMapEntry(
                    item.low.copy(), item.high.copy(), item.value.copy()
                )
            )
            link = self._segments.next(link)
        return result^

    def domain(self) -> IntervalSet[Self.T]:
        """O(s+1) owned union of nonidentity support; joins all touching runs.
        """
        var ranges = List[IntervalRange[Self.T]](capacity=len(self))
        var link = self._segments.first()
        while link:
            ref item = self._segments.at(link)
            ranges.append(IntervalRange(item.low.copy(), item.high.copy()))
            link = self._segments.next(link)
        return IntervalSet[Self.T]._from_ascending(ranges)

    def clipped(self, low: Self.T, high: Self.T) raises -> Self:
        """Owned restriction to [low,high); source remains unchanged.

        O(log(s+1) + k) time and O(k+1) space for k overlapping segments.
        Empty returns empty; reversed raises.
        """
        _check_interval(low, high)
        var result = Self()
        result._segments = self._segments.clipped(low, high)
        return result^

    def combined(self, other: Self) -> Self:
        """O(s+t+1) owned pointwise combine(self,other); inputs may alias.

        Sweep ordered endpoint events; preserve operand order, absorb identity,
        and join equal-valued neighbors by default. O(s+t+1) result storage.
        """
        var result = Self()
        result._segments = self._segments.combined(other._segments)
        return result^

    def clear(mut self):
        """Destroy all segments in O(s+1); identity everywhere."""
        self._segments.clear()

    def validate(self) -> Bool:
        """O(s+1) diagnostic: sorted, disjoint, nonidentity, joined if requested.
        """
        return self._segments.validate()
