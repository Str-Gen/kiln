"""Joining, identity-absorbing interval maps; see docs/interval-algebra.md."""
from .interval_set import IntervalSet, _check_interval


trait IntervalValuePolicy:
    """Pure, non-raising associative combine with a two-sided identity.

    Value equality must be an equivalence respected by combine. Copies must
    be independent. combine(existing,incoming) preserves operand order;
    commutativity is optional. Identity-valued segments are never stored.
    """

    comptime Value: Copyable & Deinitable & Equatable

    @staticmethod
    def identity() -> Self.Value:
        ...

    @staticmethod
    def combine(existing: Self.Value, incoming: Self.Value) -> Self.Value:
        ...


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
    counts segments, not covered points. O(s+1) storage/copy/destruction, O(1)
    move; bounds exclude endpoint/value/policy costs. Inputs are borrowed and
    returned values/snapshots independent. No references or iterators escape.
    """

    var _segments: List[IntervalMapEntry[Self.T, Self.P.Value]]

    def __init__(out self):
        """Construct empty in O(1), with identity at every point."""
        self._segments = List[IntervalMapEntry[Self.T, Self.P.Value]]()

    def __len__(self) -> Int:
        """Return canonical nonidentity segment count in O(1)."""
        return len(self._segments)

    def _append(mut self, low: Self.T, high: Self.T, value: Self.P.Value):
        # Caller supplies ordered, nonoverlapping segments.
        if not low < high or value == Self.P.identity():
            return
        if Self.join_adjacent and len(self):
            var last = len(self) - 1
            if (
                not self._segments[last].high < low
                and self._segments[last].value == value
            ):
                self._segments[last].high = high.copy()
                return
        self._segments.append(
            IntervalMapEntry(low.copy(), high.copy(), value.copy())
        )

    def _rewrite[
        mode: Int
    ](mut self, low: Self.T, high: Self.T, value: Self.P.Value) raises:
        _check_interval(low, high)
        if not low < high:
            return
        comptime if mode == 0:
            if value == Self.P.identity():
                return
        var result = Self()
        var cursor = low.copy()
        for item in self._segments:
            if not low < item.high:
                result._append(item.low, item.high, item.value)
            elif not item.low < high:
                comptime if mode != 2:
                    result._append(cursor, high, value)
                cursor = high.copy()
                result._append(item.low, item.high, item.value)
            else:
                if item.low < low:
                    result._append(item.low, low, item.value)
                var begin = low.copy()
                if begin < item.low:
                    begin = item.low.copy()
                var end = high.copy()
                if item.high < end:
                    end = item.high.copy()
                comptime if mode != 2:
                    result._append(cursor, begin, value)
                comptime if mode == 0:
                    var combined = Self.P.combine(item.value, value)
                    result._append(begin, end, combined)
                elif mode == 1:
                    result._append(begin, end, value)
                cursor = end.copy()
                if high < item.high:
                    result._append(high, item.high, item.value)
        comptime if mode != 2:
            result._append(cursor, high, value)
        self = result^

    def add(mut self, low: Self.T, high: Self.T, value: Self.P.Value) raises:
        """Combine existing then incoming value over [low,high), O(s+1).

        Fill gaps with value; absorb identity results; join equal neighbors by default.
        Empty or identity additions do nothing. Reversed raises before mutation.
        O(s+1) temporary space; all arguments borrowed, old allocation released.
        """
        self._rewrite[0](low, high, value)

    def assign(mut self, low: Self.T, high: Self.T, value: Self.P.Value) raises:
        """Replace values in [low,high), O(s+1) time/temporary space.

        Identity assignment erases coverage. Empty is a no-op; reversed raises
        before mutation. Borrow arguments and preserve values outside the range.
        """
        self._rewrite[1](low, high, value)

    def erase(mut self, low: Self.T, high: Self.T) raises:
        """Set range to identity, O(s+1) time/temporary space; may split.

        Empty is a no-op; reversed raises before mutation. This erases domain
        coverage, not arithmetic subtraction of values.
        """
        self._rewrite[2](low, high, Self.P.identity())

    def _find(self, point: Self.T) -> Int:
        var low = 0
        var high = len(self)
        while low < high:
            var mid = low + (high - low) // 2
            if point < self._segments[mid].low:
                high = mid
            else:
                low = mid + 1
        if low > 0 and point < self._segments[low - 1].high:
            return low - 1
        return -1

    def contains(self, point: Self.T) -> Bool:
        """O(log(s+1)) membership in nonidentity support; empty False."""
        return self._find(point) >= 0

    def get(self, point: Self.T) -> Self.P.Value:
        """O(log(s+1)) independent value copy, or identity outside support."""
        var index = self._find(point)
        if index < 0:
            return Self.P.identity()
        return self._segments[index].value.copy()

    def segments(self) -> List[IntervalMapEntry[Self.T, Self.P.Value]]:
        """O(s+1) independent ascending snapshot; empty returns empty."""
        return self._segments.copy()

    def domain(self) -> IntervalSet[Self.T]:
        """O(s+1) owned union of nonidentity support; joins all touching runs.
        """
        var result = IntervalSet[Self.T]()
        for item in self._segments:
            result._append(item.low, item.high)
        return result^

    def clipped(self, low: Self.T, high: Self.T) raises -> Self:
        """O(s+1) owned restriction to [low,high); source remains unchanged.

        Empty returns empty; reversed raises. O(s+1) result space bound.
        """
        _check_interval(low, high)
        var result = Self()
        for item in self._segments:
            var begin = item.low.copy()
            if begin < low:
                begin = low.copy()
            var end = item.high.copy()
            if high < end:
                end = high.copy()
            result._append(begin, end, item.value)
        return result^

    def _event(self, index: Int, active: Bool) -> Self.T:
        if active:
            return self._segments[index].high.copy()
        return self._segments[index].low.copy()

    def combined(self, other: Self) -> Self:
        """O(s+t+1) owned pointwise combine(self,other); inputs may alias.

        Sweep ordered endpoint events; preserve operand order, absorb identity,
        and join equal-valued neighbors by default. O(s+t+1) result storage.
        """
        if len(self) == 0:
            return other.copy()
        if len(other) == 0:
            return self.copy()
        var result = Self()
        var i = 0
        var j = 0
        var left_active = False
        var right_active = False
        var position = self._segments[0].low.copy()
        if other._segments[0].low < position:
            position = other._segments[0].low.copy()
        while i < len(self) or j < len(other):
            # Consume all starts/ends at this position, including adjacent runs.
            while i < len(self):
                var event = self._event(i, left_active)
                if position < event:
                    break
                if left_active:
                    i += 1
                left_active = not left_active
            while j < len(other):
                var event = other._event(j, right_active)
                if position < event:
                    break
                if right_active:
                    j += 1
                right_active = not right_active
            if i == len(self) and j == len(other):
                break
            var next = position.copy()
            if i < len(self):
                next = self._event(i, left_active)
            if j < len(other):
                var event = other._event(j, right_active)
                if i == len(self) or event < next:
                    next = event.copy()
            if left_active and right_active:
                var value = Self.P.combine(
                    self._segments[i].value, other._segments[j].value
                )
                result._append(position, next, value)
            elif left_active:
                result._append(position, next, self._segments[i].value)
            elif right_active:
                result._append(position, next, other._segments[j].value)
            position = next^
        return result^

    def clear(mut self):
        """Destroy segments and release capacity in O(s+1); identity everywhere.
        """
        self._segments = List[IntervalMapEntry[Self.T, Self.P.Value]]()

    def validate(self) -> Bool:
        """O(s+1) diagnostic: sorted, disjoint, nonidentity, joined if requested.
        """
        for i in range(len(self)):
            if (
                not self._segments[i].low < self._segments[i].high
                or self._segments[i].value == Self.P.identity()
            ):
                return False
            if i:
                if self._segments[i].low < self._segments[i - 1].high:
                    return False
                if (
                    Self.join_adjacent
                    and not self._segments[i - 1].high < self._segments[i].low
                    and self._segments[i - 1].value == self._segments[i].value
                ):
                    return False
        return True
