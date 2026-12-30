"""Canonical unions in a dense total order. See docs/continuous-sets.md."""

from std.collections import ImmSpan
from .continuous_interval import ContinuousInterval, IntervalPredicate


def _gap[
    T: Comparable & Movable & Deinitable
](left: ContinuousInterval[T], right: ContinuousInterval[T],) -> Bool:
    # A missing shared coordinate alone disconnects two open ends.
    return left.upper() < right.lower() or (
        left.upper() == right.lower()
        and not (
            left.bounds().includes_upper() or right.bounds().includes_lower()
        )
    )


struct ContinuousIntervalSet[T: Comparable & Copyable & Deinitable](
    Copyable, Movable, Sized
):
    """Own ordered nonempty components with uncovered gaps between them.

    Require stable copies and a total order without NaN endpoints.
    Copy and destroy in O(1+n) time for n components. Move in O(1).
    No owner borrows escape. Costs exclude element operations.
    """

    comptime Interval = ContinuousInterval[Self.T]
    var _items: List[Self.Interval]

    def __init__(out self):
        """Create an empty set in O(1) time and space."""
        self._items = List[Self.Interval]()

    def __len__(self) -> Int:
        """Count components in O(1), zero when empty."""
        return len(self._items)

    def ranges(self) -> List[Self.Interval]:
        """Copy the ascending components into a fresh list in O(1+n) time and space.
        """
        return self._items.copy()

    def _erase(mut self, first: Int, end: Int):
        # Move survivors left once and drop the displaced components.
        if end > first:
            for i in range(end, len(self)):
                self._items.swap_elements(i - (end - first), i)
            for _ in range(end - first):
                _ = self._items.pop()

    def _first(self, part: Self.Interval) -> Int:
        var lo = 0
        var hi = len(self)
        while lo < hi:
            var mid = lo + (hi - lo) // 2
            if _gap(self._items[mid], part):
                lo = mid + 1
            else:
                hi = mid
        return lo

    def _hull(
        self, first: Int, last: Int, part: Self.Interval
    ) -> Self.Interval:
        ref a = self._items[first]
        ref b = self._items[last]
        if a._starts_no_later(part):
            if b._ends_no_earlier(part):
                return Self.Interval._meet(a, b)
            return Self.Interval._meet(a, part)
        if b._ends_no_earlier(part):
            return Self.Interval._meet(part, b)
        return part.copy()

    def add(mut self, part: Self.Interval):
        """Borrow and join a nonempty interval. Ignore empty or reversed input.

        Worst-case O(1+n) time, O(1) scratch except for buffer growth.
        Appending separated ascending components costs amortized O(1).
        """
        if not part:
            return
        if not len(self) or _gap(self._items[len(self) - 1], part):
            self._items.append(part.copy())
            return
        var first = self._first(part)
        if _gap(part, self._items[first]):
            self._items.insert(first, part.copy())
            return
        var end = first + 1
        while end < len(self) and not _gap(part, self._items[end]):
            end += 1
        var joined = self._hull(first, end - 1, part)
        self._items[first] = joined^
        self._erase(first + 1, end)

    def remove(mut self, cut: Self.Interval):
        """Subtract a borrowed interval. Ignore empty, reversed and disjoint cuts.

        Worst-case O(1+n) time and O(1) scratch except for buffer
        growth when one component splits into two.
        """
        if not cut:
            return
        var first = self._first(cut)
        # A joinable pair can still have no common point.
        if first < len(self) and self._items[first]._before(cut):
            first += 1
        if first == len(self) or cut._before(self._items[first]):
            return
        var end = first + 1
        while end < len(self) and not cut._before(self._items[end]):
            end += 1

        var left = self._items[first].difference(cut)
        if len(left) == 2:
            # Both residues are in the same original component.
            self._items[first] = left.span()[0].copy()
            self._items.insert(first + 1, left.span()[1].copy())
            return
        var dst = first
        if len(left):
            self._items[dst] = left.span()[0].copy()
            dst += 1
        if end > first + 1:
            var right = self._items[end - 1].difference(cut)
            if len(right):
                self._items[dst] = right.span()[0].copy()
                dst += 1
        self._erase(dst, end)

    def intersection(self, other: Self) -> Self:
        """Borrow possibly identical sets and own their common coverage.

        Either empty gives empty. For n and m components take
        O(1+n+m) time and O(1) scratch plus the growing output.
        """
        var out = Self()
        var i = 0
        var j = 0
        while i < len(self) and j < len(other):
            ref a = self._items[i]
            ref b = other._items[j]
            if not (a._before(b) or b._before(a)):
                out._items.append(a.intersection(b))
            # At equal upper coordinates neither component can
            # reach any later component of the opposite sequence.
            if a.upper() <= b.upper():
                i += 1
            if b.upper() <= a.upper():
                j += 1
        return out^

    def _after(self, p: Self.T) -> Int:
        var lo = 0
        var hi = len(self)
        while lo < hi:
            var mid = lo + (hi - lo) // 2
            if p < self._items[mid].lower():
                hi = mid
            else:
                lo = mid + 1
        return lo

    def contains(self, point: Self.T) -> Bool:
        """Test a borrowed point in O(1+log(1+n)) time. Empty sets miss."""
        var i = self._after(point)
        return i > 0 and self._items[i - 1].contains(point)

    def covers(self, part: Self.Interval) -> Bool:
        """Test a borrowed interval in O(1+log(1+n)) time. Empty is covered."""
        if not part:
            return True
        var i = self._after(part.lower())
        return i > 0 and self._items[i - 1].covers(part)

    def __contains__(self, point: Self.T) -> Bool:
        """Same contract as contains(point)."""
        return self.contains(point)

    def __contains__(self, part: Self.Interval) -> Bool:
        """Same contract as covers(part)."""
        return self.covers(part)


def count_interval_members[
    d: DType,
    //,
    width: Int = 1,
](s: ContinuousIntervalSet[Scalar[d]], points: ImmSpan[Scalar[d], _]) -> Int:
    """Count members among q borrowed points. Empty inputs give zero.

    NaN points miss. Use O(width) scratch and O(1+q(1+log(1+n)))
    time. For up to eight components scan complete groups and
    scalar tails independently when width exceeds one and fits.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid interval width"
    if not len(s):
        return 0
    var total = 0
    comptime if width > 1:
        if len(s) <= 8 and len(points) >= width:
            # The components cannot share a point. Adding each
            # independent count never exceeds the input length.
            for part in s._items:
                total += IntervalPredicate(part).count[width](points)
            return total
    for p in points:
        total += Int(s.contains(p))
    return total
