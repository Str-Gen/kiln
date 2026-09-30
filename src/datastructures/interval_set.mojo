"""Canonical unions of half-open intervals; see docs/interval-algebra.md."""


@fieldwise_init
struct IntervalRange[T: Copyable & Deinitable & Comparable](Copyable, Movable):
    """Owned [low,high) snapshot. Container-produced ranges are nonempty."""

    var low: Self.T
    var high: Self.T


def _check_interval[T: Comparable](low: T, high: T) raises:
    if high < low:
        raise Error("interval high endpoint precedes low endpoint")


struct IntervalSet[T: Copyable & Deinitable & Comparable](
    Copyable, Movable, Sized
):
    """Owning union of [low,high) ranges with touching ranges joined.

    Endpoints require a stable total order and independent copies; no endpoint
    arithmetic is used. len counts stored ranges, not covered points. Storage,
    copy and destruction O(s+1); move O(1). No references escape. Bounds exclude
    endpoint costs. No concurrency guarantee. Empty ranges are valid no-ops.
    """

    var _ranges: List[IntervalRange[Self.T]]

    def __init__(out self):
        """Construct empty in O(1)."""
        self._ranges = List[IntervalRange[Self.T]]()

    def __len__(self) -> Int:
        """Return stored canonical range count in O(1)."""
        return len(self._ranges)

    def _append(mut self, low: Self.T, high: Self.T):
        # Caller supplies sorted, possibly touching/overlapping ranges.
        if not low < high:
            return
        if len(self) and not self._ranges[len(self) - 1].high < low:
            if self._ranges[len(self) - 1].high < high:
                self._ranges[len(self) - 1].high = high.copy()
        else:
            self._ranges.append(IntervalRange(low.copy(), high.copy()))

    def add(mut self, low: Self.T, high: Self.T) raises:
        """Union borrowed [low,high) into self in O(s+1); empty is a no-op.

        Reversed range raises before mutation. Merge overlaps and touching ends.
        Rebuild uses O(s+1) temporary space and releases the old allocation.
        """
        _check_interval(low, high)
        if not low < high:
            return
        var result = Self()
        var inserted = False
        for item in self._ranges:
            if not inserted and not item.low < low:
                result._append(low, high)
                inserted = True
            result._append(item.low, item.high)
        if not inserted:
            result._append(low, high)
        self = result^

    def remove(mut self, low: Self.T, high: Self.T) raises:
        """Erase coverage in [low,high), splitting as needed, in O(s+1).

        Empty is a no-op; reversed raises before mutation. O(s+1) temporary space.
        """
        _check_interval(low, high)
        if not low < high:
            return
        var result = Self()
        for item in self._ranges:
            if not low < item.high or not item.low < high:
                result._append(item.low, item.high)
            else:
                if item.low < low:
                    result._append(item.low, low)
                if high < item.high:
                    result._append(high, item.high)
        self = result^

    def _upper_bound(self, point: Self.T) -> Int:
        var low = 0
        var high = len(self)
        while low < high:
            var mid = low + (high - low) // 2
            if point < self._ranges[mid].low:
                high = mid
            else:
                low = mid + 1
        return low

    def contains(self, point: Self.T) -> Bool:
        """Borrow point; O(log(s+1)) membership. High endpoint is excluded."""
        var index = self._upper_bound(point)
        return index > 0 and point < self._ranges[index - 1].high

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
        var index = self._upper_bound(low)
        return index > 0 and not self._ranges[index - 1].high < high

    def overlaps(self, low: Self.T, high: Self.T) raises -> Bool:
        """O(log(s+1)) nonempty intersection; empty is False, reversed raises.
        """
        _check_interval(low, high)
        if not low < high:
            return False
        var index = self._upper_bound(low)
        if index > 0 and low < self._ranges[index - 1].high:
            return True
        return index < len(self) and self._ranges[index].low < high

    def ranges(self) -> List[IntervalRange[Self.T]]:
        """O(s+1) independent ascending snapshot; empty returns empty."""
        return self._ranges.copy()

    def clear(mut self):
        """Destroy all ranges and release capacity in O(s+1); empty is valid."""
        self._ranges = List[IntervalRange[Self.T]]()

    def union(self, other: Self) -> Self:
        """O(s+t+1) owned union; borrow both inputs, which may alias."""
        var result = Self()
        var i = 0
        var j = 0
        while i < len(self) or j < len(other):
            if j == len(other) or (
                i < len(self) and self._ranges[i].low < other._ranges[j].low
            ):
                result._append(self._ranges[i].low, self._ranges[i].high)
                i += 1
            else:
                result._append(other._ranges[j].low, other._ranges[j].high)
                j += 1
        return result^

    def intersection(self, other: Self) -> Self:
        """O(s+t+1) owned common coverage; borrow inputs, including self."""
        var result = Self()
        var i = 0
        var j = 0
        while i < len(self) and j < len(other):
            var low = self._ranges[i].low.copy()
            if low < other._ranges[j].low:
                low = other._ranges[j].low.copy()
            var high = self._ranges[i].high.copy()
            if other._ranges[j].high < high:
                high = other._ranges[j].high.copy()
            result._append(low, high)
            if self._ranges[i].high < other._ranges[j].high:
                i += 1
            else:
                j += 1
        return result^

    def difference(self, other: Self) -> Self:
        """O(s+t+1) owned self-minus-other coverage; inputs unchanged."""
        var result = Self()
        var j = 0
        for item in self._ranges:
            var cursor = item.low.copy()
            while j < len(other) and not cursor < other._ranges[j].high:
                j += 1
            while j < len(other) and other._ranges[j].low < item.high:
                if cursor < other._ranges[j].low:
                    result._append(cursor, other._ranges[j].low)
                if not other._ranges[j].high < item.high:
                    cursor = item.high.copy()
                    break
                cursor = other._ranges[j].high.copy()
                j += 1
            result._append(cursor, item.high)
        return result^

    def symmetric_difference(self, other: Self) -> Self:
        """O(s+t+1) owned coverage present in exactly one input."""
        var left = self.difference(other)
        var right = other.difference(self)
        return left.union(right)

    def validate(self) -> Bool:
        """O(s+1) diagnostic: nonempty, ordered, disjoint, nontouching ranges.
        """
        for i in range(len(self)):
            if not self._ranges[i].low < self._ranges[i].high:
                return False
            if i and not self._ranges[i - 1].high < self._ranges[i].low:
                return False
        return True
