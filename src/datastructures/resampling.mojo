"""Streaming samples and statistical resampling. See docs/resampling.md."""

from std.sys import size_of
from .statistics import RunningStats, StatisticsError
from std.math import isfinite
from std.collections import ImmSpan


union ResampleError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid capacity, short stream or bad draw at a zero-based position."""

    case invalid_size()
    case too_short()
    case bad_draw(Int)
    case count_overflow()
    case negative_weight(Int)
    case invalid_total()
    case invalid_ticket()
    case invalid_column()
    case nonfinite_statistic(Int)
    case nonfinite_observation(Int)
    case invalid_probability()


struct Reservoir[T: Copyable & Deinitable](Movable, Sized):
    """Single-pass sample without replacement using caller-supplied draws.

    Store at most k independent element copies and no references. O(k)
    space, O(1) moves. Returned samples are in slot order.
    """

    var _items: List[Self.T]
    var _k: Int
    var _seen: Int

    def __init__(out self, k: Int) raises ResampleError:
        """Begin empty. Require a nonnegative representable sample size."""
        if k < 0 or k > Int.max // max(1, size_of[Self.T]()):
            raise ResampleError.invalid_size()
        self._items = List[Self.T](capacity=k)
        self._k = k
        self._seen = 0

    def __len__(self) -> Int:
        """Occupied slots in O(1)."""
        return len(self._items)

    def seen(self) -> Int:
        """Number of accepted observations since reset or take, O(1)."""
        return self._seen

    def reset(mut self):
        """Destroy occupied samples and restart in O(1+occupied slots)."""
        self._items.clear()
        self._seen = 0

    def push(
        mut self, value: Self.T, draw: Some[def(Int) -> Int]
    ) raises ResampleError:
        """Consider one value in O(1) plus a draw and at most one copy.

        For positive k after the first k observations, require one independent
        uniform index in [0,bound), where bound is the new stream length.
        Invalid draws preserve state but cannot roll back the draw source.
        Reject exceeding Int.max observations before calling draw.
        """
        if self._seen == Int.max:
            raise ResampleError.count_overflow()
        if self._seen < self._k:
            self._items.append(value.copy())
        elif self._k:
            var i = draw(self._seen + 1)
            if i < 0 or i > self._seen:
                raise ResampleError.bad_draw(self._seen)
            if i < self._k:
                self._items[i] = value.copy()
        self._seen += 1

    def take(mut self) raises ResampleError -> List[Self.T]:
        """Transfer all k values and reserve fresh storage for reuse.

        Fail unchanged if fewer than k observations arrived. Zero k always
        succeeds. O(1) element work and O(k) new reserved storage.
        """
        if self._seen < self._k:
            raise ResampleError.too_short()
        var sample = List[Self.T](capacity=self._k)
        swap(sample, self._items)
        self._seen = 0
        return sample^


comptime _Mass = SIMD[DType.int128, 1]


@fieldwise_init
struct AliasCell(ImplicitlyCopyable):
    """Tickets below cut select the column itself, all others select alias."""

    var cut: Int
    var alias: Int


struct AliasSampler(Movable, Sized):
    """Exact integer alias table. Immutable after O(n) setup using O(n) space.
    """

    var _cells: List[AliasCell]
    var _total: Int

    def __init__(out self, weights: ImmSpan[Int, _]) raises ResampleError:
        """Consume no input. Require nonnegative weights with positive Int sum.
        """
        var n = len(weights)
        if n > Int.max // size_of[_Mass]():
            raise ResampleError.invalid_size()
        var total = 0
        for i in range(n):
            if weights[i] < 0:
                raise ResampleError.negative_weight(i)
            if weights[i] > Int.max - total:
                raise ResampleError.invalid_total()
            total += weights[i]
        if total == 0:
            raise ResampleError.invalid_total()
        var mass = List[_Mass](capacity=n)
        var small = List[Int](capacity=n)
        var large = List[Int](capacity=n)
        self._cells = List[AliasCell](capacity=n)
        self._total = total
        for i in range(n):
            var scaled = _Mass(weights[i]) * _Mass(n)
            mass.append(scaled)
            self._cells.append(AliasCell(total, i))
            if scaled < _Mass(total):
                small.append(i)
            else:
                large.append(i)
        # Each iteration retires one column with exactly total tickets.
        # Remaining mass equals total times the number of open columns.
        while len(small):
            var a = small.pop()
            var b = large.pop()
            self._cells[a] = AliasCell(Int(mass[a]), b)
            mass[b] -= _Mass(total) - mass[a]
            if mass[b] < _Mass(total):
                small.append(b)
            else:
                large.append(b)

    def __len__(self) -> Int:
        """Number of categories, including zero weights, in O(1)."""
        return len(self._cells)

    def total(self) -> Int:
        """Exclusive upper ticket bound, O(1)."""
        return self._total

    def cell(self, i: Int) raises ResampleError -> AliasCell:
        """Copy the cell at zero-based index i in O(1). Reject invalid indices.
        """
        if i < 0 or i >= len(self):
            raise ResampleError.invalid_column()
        return self._cells[i]

    def draw(self, column: Int, ticket: Int) raises ResampleError -> Int:
        """Map independent uniform column and ticket to a category in O(1).

        Check both zero-based ranges before sampling. The caller owns the RNG.
        """
        var c = self.cell(column)
        if ticket < 0 or ticket >= self._total:
            raise ResampleError.invalid_ticket()
        return column if ticket < c.cut else c.alias


def _percentile(sorted_values: List[Float64], p: Float64) -> Float64:
    var r = p * Float64(len(sorted_values) - 1)
    var i = Int(r)
    var f = r - Float64(i)
    var x = sorted_values[i]
    if f == 0:
        return x
    var y = sorted_values[i + 1]
    if x < 0 and y > 0:
        return (1 - f) * x + f * y
    return min(y, x + f * (y - x))


def bootstrap_interval(
    data: ImmSpan[Float64, _],
    indices: ImmSpan[Int, _],
    statistic: Some[def(List[Float64]) -> Float64],
    low: Float64,
    high: Float64,
) raises ResampleError -> Tuple[Float64, Float64]:
    """Evaluate two linearly interpolated percentiles of row statistics.

    Require finite nonempty input of length n, B positive complete rows of n
    zero-based indices, B <= 2^53 and 0 <= low <= high <= 1. Validate all
    inputs before invoking statistic on borrowed scratch in row order. Reject
    the first nonfinite result without rolling back callback side effects.
    O(n+B) extra space and O(B*(n+log(B+1))) work plus B callbacks.
    """
    var n = len(data)
    if n == 0 or len(indices) == 0 or len(indices) % n:
        raise ResampleError.invalid_size()
    var b = len(indices) // n
    if b > (1 << 53) or n > Int.max // size_of[Float64]():
        raise ResampleError.invalid_size()
    if not (0 <= low and low <= high and high <= 1):
        raise ResampleError.invalid_probability()
    for i in range(n):
        if not isfinite(data[i]):
            raise ResampleError.nonfinite_observation(i)
    for i in range(len(indices)):
        if indices[i] < 0 or indices[i] >= n:
            raise ResampleError.bad_draw(i)
    var values = List[Float64](capacity=b)
    var sample = List[Float64](length=n, fill=0)
    for row in range(b):
        for j in range(n):
            sample[j] = data[indices[row * n + j]]
        var value = statistic(sample)
        if not isfinite(value):
            raise ResampleError.nonfinite_statistic(row)
        values.append(value)
    sort[stable=True](values)
    return _percentile(values, low), _percentile(values, high)


@fieldwise_init
struct OmissionEstimate(ImplicitlyCopyable):
    """Mean and population variance after omitting one observation."""

    var mean: Float64
    var variance: Float64


def leave_one_out(
    data: ImmSpan[Float64, _]
) raises StatisticsError -> List[OmissionEstimate]:
    """Return one owned estimate per omitted index, in original order.

    Require 2..2^53 finite values. Reject any unrepresentable centered
    intermediate via StatisticsError. O(n) work and O(n) auxiliary space.
    No mutation of inputs. Merge order affects rounding.
    """
    var n = len(data)
    if n < 2:
        raise StatisticsError.insufficient_samples
    if n > (1 << 53) or n > Int.max // size_of[RunningStats]():
        raise StatisticsError.count_overflow
    var prefixes = List[RunningStats](capacity=n)
    var prefix = RunningStats()
    for i in range(n):
        prefixes.append(prefix.copy())
        if i + 1 < n:
            prefix.update(data[i])
    var output = List[OmissionEstimate](capacity=n)
    var suffix = RunningStats()
    for i in range(n - 1, -1, -1):
        # Both intervals exclude i. Merge before inserting the omitted item.
        ref combined = prefixes[i]
        combined.merge(suffix)
        output.append(
            OmissionEstimate(combined.mean(), combined.population_variance())
        )
        if i:
            suffix.update(data[i])
    output.reverse()
    return output^
