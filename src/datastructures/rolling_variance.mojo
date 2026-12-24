"""Trailing centered moments with whole-row expiry and no inverse recurrence."""

from std.math import isfinite
from .statistics import (
    StatisticsError,
    _check_stream_width,
    _advance,
    _join_moments,
)


struct _Summary[width: Int](ImplicitlyCopyable):
    comptime V = SIMD[.float64, Self.width]

    var anchor: Self.V
    var offset: Self.V
    var m2: Self.V

    def __init__(out self):
        self.anchor = Self.V(0)
        self.offset = Self.V(0)
        self.m2 = Self.V(0)

    @inline(.always)
    def append(mut self, n: Int, row: Self.V):
        if not n:
            self.anchor = row
            return
        _ = _advance(n + 1, row, self.anchor, self.offset, self.m2)

    @inline(.always)
    def join(mut self, n: Int, m: Int, other: Self):
        if m:
            _ = _join_moments(
                n,
                m,
                self.anchor,
                self.offset,
                self.m2,
                other.anchor,
                other.offset,
                other.m2,
            )


struct RollingVariance[width: Int = 1](Movable, Sized):
    """Maintain the latest k rows of 1/2/4/8 independent Float64 streams.

    A pair of stacks owns O(k*width) storage. Reconstruct reverse
    suffixes only when the older stack is exhausted. Failed updates
    preserve the observations. No samples or references escape.
    """

    comptime Row = SIMD[.float64, Self.width]
    comptime _State = _Summary[Self.width]

    var _limit: Int
    var _front: List[Self._State]
    var _back: List[Self.Row]
    var _incoming: Self._State
    var _total: Self._State

    def __init__(out self, capacity: Int) raises StatisticsError:
        """Create an empty window in O(width). Require 1 <= capacity <= 2^53."""
        _check_stream_width[Self.width]()
        if capacity <= 0 or capacity > (1 << 53):
            raise StatisticsError.invalid_window
        self._limit = capacity
        self._front = List[Self._State]()
        self._back = List[Self.Row]()
        self._incoming = Self._State()
        self._total = Self._State()

    def __len__(self) -> Int:
        """Return the number of active rows in constant time."""
        return len(self._front) + len(self._back)

    def capacity(self) -> Int:
        """Return the logical window length in constant time."""
        return self._limit

    def reset(mut self):
        """Discard rows in O(k*width) or less, retaining allocated storage."""
        self._front.clear()
        self._back.clear()
        self._incoming = Self._State()
        self._total = Self._State()

    def mean(self) raises StatisticsError -> Self.Row:
        """Return each column mean in O(width). Require a nonempty window."""
        if not len(self):
            raise StatisticsError.insufficient_samples
        return self._total.anchor + self._total.offset

    def population_variance(self) raises StatisticsError -> Self.Row:
        """Return each M2/n in O(width). Require a nonempty window."""
        if not len(self):
            raise StatisticsError.insufficient_samples
        return self._total.m2 / Float64(len(self))

    def sample_variance(self) raises StatisticsError -> Self.Row:
        """Return each M2/(n-1) in O(width). Require two or more rows."""
        if len(self) < 2:
            raise StatisticsError.insufficient_samples
        return self._total.m2 / Float64(len(self) - 1)

    def push(mut self, row: Self.Row) raises StatisticsError:
        """Append a finite row, expiring the oldest if full. Reject moment overflow.

        O(width) amortized per success, O(k*width) worst case.
        """
        if not isfinite(row).reduce_and():
            raise StatisticsError.nonfinite_input
        self._change[True](row)

    def evict(mut self) raises StatisticsError:
        """Remove the oldest row. Reject an empty window or moment overflow.

        O(width) amortized per success, O(k*width) worst case.
        """
        if not len(self):
            raise StatisticsError.insufficient_samples
        self._change[False](Self.Row(0))

    def _change[add: Bool](mut self, row: Self.Row) raises StatisticsError:
        var drop = not add or len(self) == self._limit
        var transfer = drop and not len(self._front)
        var n = len(self._front)
        var m = len(self._back)
        var incoming = self._incoming
        if transfer:
            # Stage every remaining suffix in the empty front stack.
            # Keep the original rows until the proposed total is valid.
            var suffix = Self._State()
            for i in range(m - 1, 0, -1):
                suffix.append(n, self._back[i])
                self._front.append(suffix)
                n += 1
            incoming = Self._State()
            m = 0
        elif drop:
            n -= 1
        comptime if add:
            incoming.append(m, row)
            m += 1
        var total = incoming
        if n:
            total = self._front[n - 1]
            total.join(n, m, incoming)
        if not (
            isfinite(total.anchor + total.offset) & isfinite(total.m2)
        ).reduce_and():
            if transfer:
                self._front.clear()
            raise StatisticsError.arithmetic_overflow
        if transfer:
            self._back.clear()
        elif drop:
            _ = self._front.pop()
        comptime if add:
            self._back.append(row)
        self._incoming = incoming
        self._total = total
