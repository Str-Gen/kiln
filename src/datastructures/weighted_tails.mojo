"""Exact weighted order statistics with bounded stable retention."""

from std.collections import MutSpan
from std.math import isfinite
from std.sys import size_of
from ._big_division import _left_words, _right_words
from ._exact_products import (
    _Bins,
    _Factor,
    _add_product,
    _magnitude,
    _round_bins,
)
from ._tail_index import _Totals, _extend, _sum_exact
from ._weight_grid import (
    _CumulativeWeights,
    _WeightBoundary,
    _unit_of,
    _integer_weight,
)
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
struct _Row[d: Int](Copyable, Movable):
    var key: Float64
    var weight: Float64
    var index: Int
    var columns: Array[Float64, Self.d]


def _nearer[d: Int](a: _Row[d], b: _Row[d]) -> Bool:
    return a.key < b.key or (a.key == b.key and a.index < b.index)


def _signed_total[n: Int](mut bins: Array[Int128, n]) -> BigInt:
    var negative, top = _magnitude(bins)
    var total = _integer(bins, 0, top)
    total._negative = negative
    return total^


def _shifted(value: BigInt, bits: Int) -> BigInt:
    return BigInt(
        _words=_left_words(value._words, bits), negative=value._negative
    )


@fieldwise_init
struct _LastWeight(Movable):
    # Portion of the final row in units of 2^(-1074-shift).
    var shift: Int
    var remainder: BigInt

    def include(self, dot: BigInt, value: Float64) -> BigInt:
        var scaled = _shifted(dot, self.shift)
        if not value:
            return scaled^
        var f = _Factor(value)
        var product = self.remainder * BigInt.from_unsigned(f.mantissa)
        var term = _shifted(product, f.shift)
        return scaled - term if f.sign < 0 else scaled + term


struct WeightedTailStats[columns: Int = 0](Copyable, Movable, Sized):
    """Retain a bounded number of weighted observations in a max heap.

    Choose lower values by default, upper with upper=True. Positive
    weights contribute to the exact total even after eviction. Earlier
    arrivals win ties. Attach a fixed nonnegative number of columns to
    every row, zero by default. For fixed width, copies take O(1+r)
    time and space for r retained rows. The stream uses O(capacity)
    storage. See docs/weighted-tails.md for width-dependent costs.
    """

    comptime _Record = _Row[Self.columns]
    var _capacity: Int
    var _upper: Bool
    var _count: Int
    var _unit: Int
    var _mass: _Digits
    var _heap: List[Self._Record]

    def __init__(
        out self, capacity: Int, *, upper: Bool = False
    ) raises StatisticsError:
        """Create an empty stream in O(1). Require positive capacity
        whose row storage fits in an Int byte count.
        """
        comptime assert Self.columns >= 0, "negative weighted tail column count"
        comptime assert (
            Self.columns <= (Int.max - size_of[_Row[0]]()) // size_of[Float64]()
        ), "row exceeds addressable size"
        if capacity < 1 or capacity > Int.max // size_of[Self._Record]():
            raise StatisticsError.invalid_window
        self._capacity = capacity
        self._upper = upper
        self._count = 0
        self._unit = Int.max
        self._mass = _Digits(fill=0)
        self._heap = List[Self._Record]()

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
    ) raises StatisticsError where Self.columns == 0:
        """Accept a finite observation with finite nonnegative weight.

        Ignore valid zero weights. Reject an unrepresentable count.
        No mutation on error. O(1) for discarded observations, amortized
        O(log(r+2)) for retained rows including occasional O(r) growth.
        """
        self._insert(value, weight, Array[Float64, Self.columns](fill=0))

    def update(
        mut self,
        value: Float64,
        weight: Float64 = 1,
        *,
        variates: Array[Float64, Self.columns],
    ) raises StatisticsError where Self.columns > 0:
        """Validate and copy one weighted sample and all its finite columns.

        As in the scalar update, skip valid zero weights and preserve
        the stream on error. O(d) for discarded rows, amortized
        O(d log(r+2)) for retained rows with d columns.
        """
        self._insert(value, weight, variates)

    def _insert(
        mut self,
        value: Float64,
        weight: Float64,
        variates: Array[Float64, Self.columns],
    ) raises StatisticsError:
        if not isfinite(value):
            raise StatisticsError.nonfinite_input
        _check_weight(weight)
        for column in variates:
            if not isfinite(column):
                raise StatisticsError.nonfinite_input
        if not weight:
            return
        if self._count == Int.max:
            raise StatisticsError.count_overflow
        var item = Self._Record(
            -value if self._upper else value,
            weight,
            self._count,
            variates.copy(),
        )
        var f = _Factor(weight)
        self._unit = min(self._unit, _unit_of(f))
        _ = _accumulate(self._mass, f)
        self._count += 1
        var i = len(self._heap)
        if i < self._capacity:
            self._heap.append(item^)
            while i > 0:
                var parent = (i - 1) // 2
                if not _nearer(self._heap[parent], self._heap[i]):
                    break
                self._heap.swap_elements(parent, i)
                i = parent
        elif _nearer(item, self._heap[0]):
            self._heap[0] = item^
            _sift_down(MutSpan(self._heap), 0, _nearer[Self.columns])

    def snapshot(
        self, *, index_means: Bool = False
    ) -> WeightedTailSummary[Self.columns]:
        """Copy and order r rows and build cuts in O(1+r log(r+1)) time.

        The independent O(1+r) result survives updates and reset.
        For repeated means index exact prefixes at an additional cost
        of up to (columns+2)*r binary64 values and one linear scan.
        """
        return WeightedTailSummary[Self.columns](self, index_means=index_means)


struct WeightedTailSummary[columns: Int = 0](Copyable, Movable, Sized):
    """Own sorted weighted samples and exact binary64 query boundaries."""

    var _count: Int
    var _upper: Bool
    var _weight: Float64
    var _mass: BigInt
    var _rows: List[_Row[Self.columns]]
    var _cuts: List[Float64]
    var _index: List[_Totals[Self.columns]]

    def __init__(
        out self,
        source: WeightedTailStats[Self.columns],
        *,
        index_means: Bool = False,
    ):
        """Own an independent copy. Same bounds as source.snapshot()."""
        self._count = source._count
        self._upper = source._upper
        self._weight = source.total_weight()
        self._rows = source._heap.copy()
        self._cuts = List[Float64](capacity=len(self._rows))
        self._index = List[_Totals[Self.columns]]()
        if not self._rows:
            self._mass = BigInt()
            return
        _heap_sort(MutSpan(self._rows), _nearer[Self.columns])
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

        if index_means and grid._small and isfinite(self._weight):
            self._index = List[_Totals[Self.columns]](capacity=len(self._rows))
            var prefix = _Totals[Self.columns]()
            for row in self._rows:
                if not prefix.advance(row.key, row.weight, row.columns):
                    break
                self._index.append(prefix.copy())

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
        return self._mean[False](p)

    def coherent_mean(self, p: Float64) raises StatisticsError -> Float64:
        """Average just the requested mass through cut(p).

        Use the exact fraction of the last row, then round once with
        +0 for an exact zero. Same errors and costs as whole_mean(p).
        """
        return self._mean[True](p)

    def _portion(self, p: Float64, mut mass: BigInt) -> _LastWeight:
        # p = P / 2^shift. Replace the prefix mass with the requested
        # mass on this finer grid. Upper queries subtract before rounding.
        var unit = _unit_of(_Factor(p))
        var shift = 1074 - unit
        var target = self._mass * _integer_weight(p, unit)
        if self._upper:
            target = _shifted(self._mass, shift) - target
        var remaining = target - _shifted(mass, shift)
        mass = target^
        return _LastWeight(shift, remaining^)

    def _indexed[
        coherent: Bool
    ](self, end: Int, p: Float64) -> Tuple[Float64, Float64, Float64]:
        # Return exact mass, score and final weight, or zero mass
        # if a fractional boundary needs the full integer calculation.
        comptime if not coherent:
            ref row = self._index[end]
            return row.mass, row.score, 0
        else:
            var mass = _extend(0, p, self._weight)
            if self._upper:
                mass = _sum_exact(self._weight, -mass)
            var part = _sum_exact(
                mass, -self._index[end - 1].mass
            ) if end else mass
            var start = self._index[end - 1].score if end else Float64(0)
            var score = _extend(start, self._rows[end].key, part)
            if not isfinite(part) or not isfinite(score):
                return 0, 0, 0
            return mass, score, part

    def _mean[
        coherent: Bool
    ](self, p: Float64) raises StatisticsError -> Float64:
        var end = self._position(p)
        if self._rows[0].key == self._rows[end].key:
            var x = self._rows[end].key
            return x if x else 0
        if end < len(self._index):
            var total, score, _ = self._indexed[coherent](end, p)
            if total:
                return score / total if score else 0
        var mass, dot = self._prefix(end + Int(not coherent))
        comptime if coherent:
            var last = self._portion(p, mass)
            dot = last.include(dot, self._rows[end].key)
        return _ratio_to_float64(dot, mass, -1074)

    def _column(self, stop: Int, column: Int) -> BigInt:
        var dot = _Bins(fill=0)
        for i in range(stop):
            ref row = self._rows[i]
            _add_product(
                dot, _Factor(row.columns[column]), _Factor(row.weight), 1
            )
        return _signed_total(dot)

    def variate_means(
        self, p: Float64, *, relative: Bool = False
    ) raises StatisticsError -> Array[Float64, Self.columns] where (
        Self.columns > 0
    ):
        """Own the whole-row means of all d associated columns at cut(p).

        Relative means use the exact weighted sample sum as denominator.
        A zero denominator raises zero_tail_mean, an unrepresentable
        ratio raises arithmetic_overflow. Same cut errors. No mutation.
        O(d*rank+log(r+1)) time, O(d) result, O(1) bounded scratch.
        """
        return self._means[False](p, relative)

    def coherent_variate_means(
        self, p: Float64, *, relative: Bool = False
    ) raises StatisticsError -> Array[Float64, Self.columns] where (
        Self.columns > 0
    ):
        """Average associated columns on the same mass as coherent_mean.

        Return owned absolute means or relative contributions. Use the
        same checks, errors and costs as variate_means.
        """
        return self._means[True](p, relative)

    def _try_columns[
        coherent: Bool
    ](
        self,
        end: Int,
        p: Float64,
        relative: Bool,
        mut result: Array[Float64, Self.columns],
    ) raises StatisticsError -> Bool:
        var mass, score, part = self._indexed[coherent](end, p)
        if not mass:
            return False
        if relative and not score:
            raise StatisticsError.zero_tail_mean
        var denominator = score if relative else mass
        for j in range(Self.columns):
            var dot: Float64
            comptime if coherent:
                var start = self._index[end - 1].columns[j] if end else Float64(
                    0
                )
                dot = _extend(start, self._rows[end].columns[j], part)
                if not isfinite(dot):
                    return False
            else:
                dot = self._index[end].columns[j]
            result[j] = dot / denominator if dot else 0
            if not isfinite(result[j]):
                raise StatisticsError.arithmetic_overflow
        return True

    def _means[
        coherent: Bool
    ](self, p: Float64, relative: Bool) raises StatisticsError -> Array[
        Float64, Self.columns
    ]:
        var end = self._position(p)
        var result = Array[Float64, Self.columns](fill=0)
        if end < len(self._index) and self._try_columns[coherent](
            end, p, relative, result
        ):
            return result^
        var stop = end + Int(not coherent)
        var mass, score = self._prefix(stop)
        var last = _LastWeight(0, BigInt())
        comptime if coherent:
            last = self._portion(p, mass)
            if relative:
                score = last.include(score, self._rows[end].key)
        if relative and not score:
            raise StatisticsError.zero_tail_mean
        var negative = score._negative
        score._negative = False
        for j in range(Self.columns):
            var dot = self._column(stop, j)
            comptime if coherent:
                dot = last.include(dot, self._rows[end].columns[j])
            if relative:
                if negative and dot:
                    dot._negative = not dot._negative
                result[j] = _ratio_to_float64(dot, score)
                if not isfinite(result[j]):
                    raise StatisticsError.arithmetic_overflow
            else:
                result[j] = _ratio_to_float64(dot, mass, -1074)
        return result^
