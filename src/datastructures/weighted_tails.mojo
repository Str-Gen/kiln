"""Exact weighted order statistics with bounded stable retention."""

from std.collections import MutSpan
from std.math import isfinite
from std.sys import size_of
from ._big_division import _right_words
from ._exact_products import (
    _Bins,
    _Factor,
    _add_product,
    _magnitude,
    _round_bins,
)
from ._weight_grid import _CumulativeWeights, _WeightBoundary, _unit_of
from .big_integer import BigInt
from .big_rational import _ratio_to_float64
from .bounds import lower_bound
from .selection import _heap_sort, _sift_down
from .statistics import StatisticsError
from .summation_condition import _Digits, _accumulate, _integer
from .weighted_moments import _check_weight


@fieldwise_init
struct WeightedTailCut(ImplicitlyCopyable):
    """Owned boundary row. Rank is one-based from the selected extreme.

    Index is zero-based among positive-weight arrivals. Weight is the
    full weight of that observation, including any excess over the target.
    """

    var value: Float64
    var weight: Float64
    var index: Int
    var rank: Int


@fieldwise_init
struct _Row(ImplicitlyCopyable):
    var key: Float64
    var weight: Float64
    var index: Int


def _nearer(a: _Row, b: _Row) -> Bool:
    return a.key < b.key or (a.key == b.key and a.index < b.index)


def _signed_total[n: Int](mut bins: Array[Int128, n]) -> BigInt:
    var negative, top = _magnitude(bins)
    var total = _integer(bins, 0, top)
    total._negative = negative
    return total^


struct WeightedTailStats(Copyable, Movable, Sized):
    """Retain a bounded number of weighted observations in a max heap.

    Choose lower values by default, upper with upper=True. Positive
    weights contribute to the exact total even after eviction. Earlier
    arrivals win ties. Copies take O(1+r) time and space for r retained rows.
    The stream uses O(capacity) storage. See docs/weighted-tails.md.
    """

    var _capacity: Int
    var _upper: Bool
    var _count: Int
    var _unit: Int
    var _mass: _Digits
    var _heap: List[_Row]

    def __init__(
        out self, capacity: Int, *, upper: Bool = False
    ) raises StatisticsError:
        """Create an empty stream in O(1). Require positive capacity
        whose row storage fits in an Int byte count.
        """
        if capacity < 1 or capacity > Int.max // size_of[_Row]():
            raise StatisticsError.invalid_window
        self._capacity = capacity
        self._upper = upper
        self._count = 0
        self._unit = Int.max
        self._mass = _Digits(fill=0)
        self._heap = List[_Row]()

    def __len__(self) -> Int:
        """Return the retained row count in O(1), initially zero."""
        return len(self._heap)

    def count(self) -> Int:
        """Count all positive-weight observations in O(1), initially zero."""
        return self._count

    def total_weight(self) -> Float64:
        """Round all weights once in O(1). Return +0 if empty, +inf on overflow.
        """
        var digits = self._mass.copy()
        return _round_bins[0](digits)

    def reset(mut self):
        """Clear up to r retained rows in O(1+r). Preserve side and capacity."""
        self._count = 0
        self._unit = Int.max
        self._mass = _Digits(fill=0)
        self._heap.clear()

    def update(
        mut self, value: Float64, weight: Float64 = 1
    ) raises StatisticsError:
        """Accept a finite observation with finite nonnegative weight.

        Ignore valid zero weights. Reject an unrepresentable count.
        No mutation on error. O(1) for discarded observations, amortized
        O(log(r+2)) for retained rows including occasional O(r) growth.
        """
        if not isfinite(value):
            raise StatisticsError.nonfinite_input
        _check_weight(weight)
        if not weight:
            return
        if self._count == Int.max:
            raise StatisticsError.count_overflow
        var item = _Row(-value if self._upper else value, weight, self._count)
        var f = _Factor(weight)
        self._unit = min(self._unit, _unit_of(f))
        _ = _accumulate(self._mass, f)
        self._count += 1
        var i = len(self._heap)
        if i < self._capacity:
            self._heap.append(item)
            while i > 0:
                var parent = (i - 1) // 2
                if not _nearer(self._heap[parent], item):
                    break
                self._heap[i] = self._heap[parent]
                i = parent
            self._heap[i] = item
        elif _nearer(item, self._heap[0]):
            self._heap[0] = item
            _sift_down(MutSpan(self._heap), 0, _nearer)

    def snapshot(self) -> WeightedTailSummary:
        """Copy and order r rows and build cuts in O(1+r log(r+1)) time.

        The independent O(1+r) result survives updates and reset.
        """
        return WeightedTailSummary(self)


struct WeightedTailSummary(Copyable, Movable, Sized):
    """Own sorted weighted samples and exact binary64 query boundaries."""

    var _count: Int
    var _upper: Bool
    var _weight: Float64
    var _mass: BigInt
    var _rows: List[_Row]
    var _cuts: List[Float64]

    def __init__(out self, source: WeightedTailStats):
        """Own an independent copy. Same bounds as source.snapshot()."""
        self._count = source._count
        self._upper = source._upper
        self._weight = source.total_weight()
        self._rows = source._heap.copy()
        self._cuts = List[Float64](capacity=len(self._rows))
        if not self._rows:
            self._mass = BigInt()
            return
        _heap_sort(MutSpan(self._rows), _nearer)
        var digits = source._mass.copy()
        self._mass = _signed_total(digits)
        var scaled = BigInt(
            _words=_right_words(self._mass._words, source._unit, False),
            negative=False,
        )
        var grid = _CumulativeWeights(scaled_total=scaled^, unit=source._unit)
        if self._upper:
            for i in range(len(self._rows)):
                self._rows[i].key = -self._rows[i].key
                # Sign inversion makes both lookup arrays ascending.
                self._cuts.append(
                    -grid.advance[_WeightBoundary.upper](self._rows[i].weight)
                )
        else:
            for row in self._rows:
                self._cuts.append(
                    grid.advance[_WeightBoundary.lower](row.weight)
                )

    def __len__(self) -> Int:
        """Return the number retained in O(1), zero for an empty stream."""
        return len(self._rows)

    def count(self) -> Int:
        """Return the positive row count including evictions in O(1)."""
        return self._count

    def total_weight(self) -> Float64:
        """Return the rounded total in O(1), +0 if empty, +inf on overflow."""
        return self._weight

    def _position(self, p: Float64) raises StatisticsError -> Int:
        if not isfinite(p) or p <= 0 or p >= 1:
            raise StatisticsError.invalid_probability
        var i = lower_bound(self._cuts, -p if self._upper else p)
        if i == len(self):
            raise StatisticsError.insufficient_samples
        return i

    def cut(self, p: Float64) raises StatisticsError -> WeightedTailCut:
        """Find the first row covering p of total mass, or 1-p from above.

        Use exact binary64 inputs and require 0<p<1. Empty or too short
        a retained tail raises insufficient_samples. O(1+log(r+1)) time
        on r retained rows, O(1) space. Return a copy.
        """
        var i = self._position(p)
        ref row = self._rows[i]
        return WeightedTailCut(row.key, row.weight, row.index, i + 1)

    def quantile(self, p: Float64) raises StatisticsError -> Float64:
        """Return cut(p).value under the same validity and cost bounds."""
        return self._rows[self._position(p)].key

    def _prefix(self, stop: Int) -> Tuple[BigInt, BigInt]:
        # Return exact weight and weighted value in units of 2^-1074
        # and 2^-2148 respectively, excluding the row at stop.
        var mass = _Digits(fill=0)
        var dot = _Bins(fill=0)
        for i in range(stop):
            ref row = self._rows[i]
            var weight = _Factor(row.weight)
            _ = _accumulate(mass, weight)
            _add_product(dot, _Factor(row.key), weight, 1)
        return _signed_total(mass), _signed_total(dot)

    def whole_mean(self, p: Float64) raises StatisticsError -> Float64:
        """Average all rows through cut(p), using the whole boundary weight.

        Same errors as cut. Round once, with +0 for an exact zero.
        O(rank+log(r+1)) time and O(1) bounded scratch. No mutation.
        """
        var end = self._position(p)
        if self._rows[0].key == self._rows[end].key:
            var x = self._rows[end].key
            return x if x else 0
        var mass, dot = self._prefix(end + 1)
        return _ratio_to_float64(dot, mass, -1074)
