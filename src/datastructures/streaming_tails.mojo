"""Calibrated probability histograms and exact bounded order statistics."""

from std.collections import MutSpan
from std.math import ceil, isfinite
from std.sys import size_of
from ._compensated import _Compensated
from .bounds import _ascending
from .selection import _sift_down
from .statistics import StatisticsError, _check_stream_width


struct StreamingDensity[width: Int = 1](Copyable, Movable, Sized):
    """Estimate probability masses on bins fixed by an initial sample.

    Track 1, 2, 4 or 8 independent columns with a common weight per row.
    The first cache_size positive rows set permanent edges for each
    column. Include a lower and upper flow bin. Copies are independent.
    See docs/streaming-tails.md for costs, boundaries and errors.
    """

    comptime Row = SIMD[DType.float64, Self.width]
    var _limit: Int
    var _count: Int
    var _total: Float64
    var _rows: List[Self.Row]
    var _weights: List[Float64]
    var _edges: List[Self.Row]
    var _mass: List[Self.Row]
    var _inverse: Self.Row

    def __init__(out self, cache_size: Int, bins: Int) raises StatisticsError:
        """Require a positive sample count and a positive regular bin count."""
        _check_stream_width[Self.width]()
        comptime limit = Int.max // size_of[Self.Row]()
        if (
            cache_size < 1
            or cache_size > limit
            or cache_size > 1 << 53
            or bins < 1
            or bins > limit - 2
        ):
            raise StatisticsError.invalid_window
        self._limit = cache_size
        self._count = 0
        self._total = 0
        self._rows = List[Self.Row]()
        self._weights = List[Float64]()
        self._edges = List[Self.Row]()
        self._inverse = Self.Row(0)
        self._mass = List[Self.Row](length=bins + 2, fill=Self.Row(0))

    def reset(mut self):
        """Clear all observations, including the calibration sample."""
        self._count = 0
        self._total = 0
        self._rows.clear()
        self._weights.clear()
        self._edges.clear()
        for i in range(len(self._mass)):
            self._mass[i] = Self.Row(0)

    def count(self) -> Int:
        """Return the number of positive-weight observations."""
        return self._count

    def total_weight(self) -> Float64:
        """Return the sum of the accepted weights."""
        return self._total

    def ready(self) -> Bool:
        """Return whether the calibration sample is complete."""
        return self._count >= self._limit

    def __len__(self) -> Int:
        """Count regular bins and both flow bins."""
        return len(self._mass)

    def bin(self, i: Int) raises StatisticsError -> Tuple[Self.Row, Self.Row]:
        """Return the bin label and its mass divided by total weight.

        Regular bins include the left edge and exclude the right. The
        first label extrapolates one step below the calibrated minimum.
        The final bin includes every value at or above its label.
        """
        if i < 0 or i >= len(self):
            raise StatisticsError.invalid_window
        if not self.ready():
            raise StatisticsError.insufficient_samples
        return self._edges[i], self._mass[i] / self._total

    def _calibrate(mut self, last: Self.Row) raises StatisticsError:
        var lo = last
        var hi = last
        for x in self._rows:
            lo = x.lt(lo).select(x, lo)
            hi = x.gt(hi).select(x, hi)
        var step = (hi - lo) / Float64(len(self) - 2)
        var edges = List[Self.Row](capacity=len(self))
        for i in range(len(self)):
            var edge = lo + Float64(i - 1) * step
            if not isfinite(edge).reduce_and():
                raise StatisticsError.arithmetic_overflow
            if i and (lo.lt(hi) & edge.le(edges[i - 1])).reduce_or():
                raise StatisticsError.arithmetic_overflow
            edges.append(edge)
        # Zero and subnormal spacings may lack a finite reciprocal.
        var reciprocal = Self.Row(1) / step.gt(0).select(step, Self.Row(1))
        self._inverse = isfinite(reciprocal).select(reciprocal, Self.Row(0))
        self._edges = edges^

    @inline(.always)
    def _add(mut self, x: Self.Row, w: Float64):
        var last = len(self._edges) - 1
        var start = self._edges[1]
        var finish = self._edges[last]
        var estimate = (x - start) * self._inverse
        # Mask away possible overflow on far outliers. The regular
        # range has a finite difference by the calibration check.
        estimate = x.lt(start).select(Self.Row(-1), estimate)
        estimate = x.ge(finish).select(Self.Row(Float64(last - 1)), estimate)
        estimate = estimate.gt(Float64(last - 1)).select(
            Self.Row(Float64(last - 1)), estimate
        )
        var slots = estimate.cast[DType.int]() + 1
        comptime for j in range(Self.width):
            var pos = min(last, slots[j])
            # Rounded differences can select a neighbor, especially
            # close to a large offset. Certify the actual half-open bin.
            if (pos > 0 and x[j] < self._edges[pos][j]) or (
                pos < last and x[j] >= self._edges[pos + 1][j]
            ):
                var lo = 0
                var hi = last + 1
                while hi - lo > 1:
                    var mid = (lo + hi) // 2
                    if x[j] < self._edges[mid][j]:
                        hi = mid
                    else:
                        lo = mid
                pos = lo
            self._mass[pos][j] += w

    def update(
        mut self, row: Self.Row, weight: Float64 = 1
    ) raises StatisticsError:
        """Accept a finite row with nonnegative weight.

        Ignore zero mass. A failed calibration or invalid row changes
        no observations. Do not merge streams with independent grids.
        """
        if not isfinite(row).reduce_and() or not isfinite(weight):
            raise StatisticsError.nonfinite_input
        if weight < 0:
            raise StatisticsError.invalid_weight
        if weight == 0:
            return
        if self._count >= 1 << 53:
            raise StatisticsError.count_overflow
        var total = self._total + weight
        if not isfinite(total) or total <= self._total:
            raise StatisticsError.arithmetic_overflow
        if self.ready():
            self._add(row, weight)
        elif self._count + 1 < self._limit:
            self._rows.append(row)
            self._weights.append(weight)
        else:
            self._calibrate(row)
            for i in range(self._count):
                self._add(self._rows[i], self._weights[i])
            self._rows = List[Self.Row]()
            self._weights = List[Float64]()
            self._add(row, weight)
        self._count += 1
        self._total = total


struct TailStats(Copyable, Movable, Sized):
    """Keep up to k smallest observations, or the largest with upper=True.

    O(k) space. A retained update costs O(log(k+1)) and a rejected
    candidate costs O(1). Copies and snapshots own their records.
    """

    var _capacity: Int
    var _upper: Bool
    var _count: Int
    var _heap: List[Float64]

    def __init__(
        out self, capacity: Int, *, upper: Bool = False
    ) raises StatisticsError:
        """Accept a positive capacity and an optional upper-tail direction."""
        if capacity < 1 or capacity > Int.max // size_of[Float64]():
            raise StatisticsError.invalid_window
        self._capacity = capacity
        self._upper = upper
        self._count = 0
        self._heap = List[Float64]()

    def count(self) -> Int:
        """Count all finite observations, including evicted values."""
        return self._count

    def __len__(self) -> Int:
        """Return the number currently retained."""
        return len(self._heap)

    def reset(mut self):
        """Clear the sample and count without changing side or capacity."""
        self._heap.clear()
        self._count = 0

    def update(mut self, value: Float64) raises StatisticsError:
        """Accept a finite sample. Ties at the cutoff need no replacement."""
        if not isfinite(value):
            raise StatisticsError.nonfinite_input
        if self._count >= 1 << 53:
            raise StatisticsError.count_overflow
        self._count += 1
        # The maximum stored key is the least extreme retained sample.
        var key = -value if self._upper else value
        var i = len(self._heap)
        if i < self._capacity:
            self._heap.append(key)
            while i > 0:
                var parent = (i - 1) // 2
                if key <= self._heap[parent]:
                    break
                self._heap[i] = self._heap[parent]
                i = parent
            self._heap[i] = key
        elif key < self._heap[0]:
            self._heap[0] = key
            _sift_down(MutSpan(self._heap), 0, _ascending[Float64])

    def snapshot(self) -> TailSummary:
        """Own a sorted copy of r retained values at O(r log(r+1)) cost."""
        return TailSummary(self)


struct TailSummary(Copyable, Movable, Sized):
    """Frozen order statistics from a TailStats stream. Queries do not mutate.
    """

    var _count: Int
    var _upper: Bool
    var _sample: List[Float64]

    def __init__(out self, source: TailStats):
        """Snapshot a stream independently of future updates and resets."""
        self._count = source._count
        self._upper = source._upper
        self._sample = source._heap.copy()
        sort(self._sample)
        if self._upper:
            for i in range(len(self._sample)):
                self._sample[i] = -self._sample[i]

    def __len__(self) -> Int:
        """Return the largest available one-based rank."""
        return len(self._sample)

    def count(self) -> Int:
        """Return the full observation count at the snapshot."""
        return self._count

    def _rank(self, p: Float64) raises StatisticsError -> Tuple[Int, Float64]:
        if not isfinite(p) or p <= 0 or p >= 1:
            raise StatisticsError.invalid_probability
        var mass = Float64(self._count) * (1 - p if self._upper else p)
        var rank = Int(ceil(mass))
        if rank <= 0 or rank > len(self._sample):
            raise StatisticsError.insufficient_samples
        return rank, mass

    def quantile(self, p: Float64) raises StatisticsError -> Float64:
        """Return rank ceil(n*p) from below or ceil(n*(1-p)) from above.

        Use binary64 operations and 0 < p < 1. Include the last
        retained rank. O(1) time and space.
        """
        var rank, _ = self._rank(p)
        return self._sample[rank - 1]

    def mean(
        self, p: Float64, *, fractional: Bool = True
    ) raises StatisticsError -> Float64:
        """Average the extreme mass, using a fractional final observation.

        Set fractional=False to include the final observation in full.
        Require the same retained rank as quantile. O(rank) time and
        O(1) scratch. Use compensated addition and rescale on overflow.
        """
        var rank, mass = self._rank(p)
        var last = self._sample[rank - 1]
        if rank == 1 or self._sample[0] == last:
            return last
        if not fractional:
            mass = Float64(rank)
        var part = mass - Float64(rank - 1)
        var sum = _Compensated()
        for i in range(rank - 1):
            sum.add(self._sample[i])
        sum.add(last * part)
        var result = sum.value() / mass
        if not isfinite(result):
            var scale = max(abs(self._sample[0]), abs(last))
            var scaled = _Compensated()
            for i in range(rank - 1):
                scaled.add(self._sample[i] / scale)
            scaled.add(last / scale * part)
            result = (
                min(Float64(1), max(Float64(-1), scaled.value() / mass)) * scale
            )
        return min(
            max(result, min(self._sample[0], last)), max(self._sample[0], last)
        )
