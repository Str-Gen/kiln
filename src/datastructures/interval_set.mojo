"""Canonical unions of half-open intervals; see docs/interval-algebra.md."""

from ._interval_segments import IntervalValuePolicy, _SegmentTree


@fieldwise_init
struct IntervalRange[T: Copyable & Deinitable & Comparable](Copyable, Movable):
    """Owned [low,high) snapshot. Container-produced ranges are nonempty."""

    var low: Self.T
    var high: Self.T


def _check_interval[T: Comparable](low: T, high: T) raises:
    if high < low:
        raise Error("interval high endpoint precedes low endpoint")


struct _Coverage(IntervalValuePolicy):
    """A covered point is True, so equal neighbors always join."""

    comptime Value = Bool

    @staticmethod
    def identity() -> Bool:
        return False

    @staticmethod
    def combine(existing: Bool, incoming: Bool) -> Bool:
        return existing or incoming


struct IntervalSet[T: Copyable & Deinitable & Comparable](
    Copyable, Movable, Sized
):
    """Owning union of [low,high) ranges with touching ranges joined.

    Endpoints require a stable total order and independent copies; no endpoint
    arithmetic is used. len counts stored ranges, not covered points. Ranges
    live in a red-black tree. Storage, copy and destruction O(s+1); move O(1).
    In edit bounds, k counts stored ranges that meet or touch the edited one.
    No references escape. Bounds exclude endpoint costs. No concurrency
    guarantee. Empty ranges are valid no-ops.
    """

    comptime _Tree = _SegmentTree[Self.T, _Coverage, True]

    var _ranges: Self._Tree

    def __init__(out self):
        """Construct empty in O(1)."""
        self._ranges = Self._Tree()

    @staticmethod
    def _from_ascending(ranges: List[IntervalRange[Self.T]]) -> Self:
        # Ranges are sorted by low and disjoint, but may touch. O(k+1).
        var pieces = List[Self._Tree.Segment](capacity=len(ranges))
        for item in ranges:
            Self._Tree.append(pieces, item.low, item.high, True)
        var result = Self()
        result._ranges = Self._Tree(pieces^)
        return result^

    def __len__(self) -> Int:
        """Return stored canonical range count in O(1)."""
        return len(self._ranges)

    def add(mut self, low: Self.T, high: Self.T) raises:
        """Union borrowed [low,high) into self; empty is a no-op.

        Reversed range raises before mutation. Merge overlaps and touching ends.
        O(log(s+1) + k) worst-case time, O(k+1) temporary space.
        """
        _check_interval(low, high)
        if low < high:
            self._ranges.rewrite[1](low, high, True)

    def remove(mut self, low: Self.T, high: Self.T) raises:
        """Erase coverage in [low,high), splitting as needed.

        Empty is a no-op; reversed raises before mutation. O(log(s+1) + k)
        worst-case time, O(k+1) temporary space.
        """
        _check_interval(low, high)
        if low < high:
            self._ranges.rewrite[2](low, high, False)

    def contains(self, point: Self.T) -> Bool:
        """Borrow point; O(log(s+1)) membership. High endpoint is excluded."""
        return Bool(self._ranges.find(point))

    def __contains__(self, point: Self.T) -> Bool:
        """Membership operator; same contract as contains."""
        return self.contains(point)

    def covers(self, low: Self.T, high: Self.T) raises -> Bool:
        """O(log(s+1)) full-range coverage; every empty range is covered.

        Reversed range raises; no mutation or endpoint consumption.
        """
        _check_interval(low, high)
        if not low < high:
            return True
        var found = self._ranges.find(low)
        return Bool(found) and not self._ranges.at(found).high < high

    def overlaps(self, low: Self.T, high: Self.T) raises -> Bool:
        """O(log(s+1)) nonempty intersection; empty is False, reversed raises.
        """
        _check_interval(low, high)
        if not low < high:
            return False
        var found = self._ranges.seek(low)
        return Bool(found) and self._ranges.at(found).low < high

    def ranges(self) -> List[IntervalRange[Self.T]]:
        """O(s+1) independent ascending snapshot; empty returns empty."""
        var result = List[IntervalRange[Self.T]](capacity=len(self))
        var link = self._ranges.first()
        while link:
            ref item = self._ranges.at(link)
            result.append(IntervalRange(item.low.copy(), item.high.copy()))
            link = self._ranges.next(link)
        return result^

    def clear(mut self):
        """Destroy all ranges and release storage in O(s+1); empty is valid."""
        self._ranges.clear()

    def union(self, other: Self) -> Self:
        """O(s+t+1) owned union; borrow both inputs, which may alias."""
        var result = Self()
        result._ranges = self._ranges.combined(other._ranges)
        return result^

    def intersection(self, other: Self) -> Self:
        """O(s+t+1) owned common coverage; borrow inputs, including self."""
        var pieces = List[Self._Tree.Segment]()
        var a = self._ranges.first()
        var b = other._ranges.first()
        while a and b:
            ref left = self._ranges.at(a)
            ref right = other._ranges.at(b)
            var low = left.low.copy()
            if low < right.low:
                low = right.low.copy()
            var high = left.high.copy()
            if right.high < high:
                high = right.high.copy()
            Self._Tree.append(pieces, low, high, True)
            if left.high < right.high:
                a = self._ranges.next(a)
            else:
                b = other._ranges.next(b)
        var result = Self()
        result._ranges = Self._Tree(pieces^)
        return result^

    def difference(self, other: Self) -> Self:
        """O(s+t+1) owned self-minus-other coverage; inputs unchanged."""
        var pieces = List[Self._Tree.Segment]()
        var a = self._ranges.first()
        var b = other._ranges.first()
        while a:
            ref item = self._ranges.at(a)
            var cursor = item.low.copy()
            while b and not cursor < other._ranges.at(b).high:
                b = other._ranges.next(b)
            while b and other._ranges.at(b).low < item.high:
                ref hole = other._ranges.at(b)
                Self._Tree.append(pieces, cursor, hole.low, True)
                cursor = hole.high.copy()
                if not hole.high < item.high:
                    break
                b = other._ranges.next(b)
            Self._Tree.append(pieces, cursor, item.high, True)
            a = self._ranges.next(a)
        var result = Self()
        result._ranges = Self._Tree(pieces^)
        return result^

    def symmetric_difference(self, other: Self) -> Self:
        """O(s+t+1) owned coverage present in exactly one input."""
        var left = self.difference(other)
        var right = other.difference(self)
        return left.union(right)

    def validate(self) -> Bool:
        """O(s+1) diagnostic: nonempty, ordered, disjoint, nontouching ranges.
        """
        return self._ranges.validate()
