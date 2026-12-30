"""Transactional streaming Float64 moments with centered, pairwise merges."""

from std.bit import log2_floor
from std.collections import ImmSpan
from std.math import isfinite


enum StatisticsError(Equatable, ImplicitlyCopyable, Writable):
    """Failure leaves the receiver unchanged."""

    case insufficient_samples
    case nonfinite_input
    case count_overflow
    case arithmetic_overflow
    case invalid_state
    case invalid_variance
    case invalid_rule
    case invalid_neighbors
    case tied_sample
    case zero_power
    case invalid_fit
    case convergence_failure
    case constant_sample
    case invalid_lag
    case length_mismatch
    case invalid_weight
    case invalid_window
    case invalid_probability
    case zero_tail_mean


trait _MergeableStats(Copyable, Deinitable, Movable):
    """Combine valid partial summaries after checking total count capacity."""

    def _combine(mut self, other: Self) raises StatisticsError:
        ...


def _merge_lanes[
    width: Int, T: _MergeableStats
](mut result: T, mut parts: Array[T, width]) raises StatisticsError:
    # Each live left endpoint covers a block of stride adjacent lanes.
    comptime for level in range(log2_floor(width)):
        comptime stride = 1 << level
        for j in range(0, width, 2 * stride):
            var right = parts[j + stride].copy()
            parts[j]._combine(right)
    result._combine(parts[0])


def _check_stream_width[width: Int]():
    comptime assert width in (1, 2, 4, 8), "invalid stream width"


@inline(.always)
def _advance[
    width: SIMDLength
](
    n: Int,
    x: SIMD[.float64, width],
    anchor: SIMD[.float64, width],
    mut offset: SIMD[.float64, width],
    mut m2: SIMD[.float64, width],
) -> Tuple[SIMD[.float64, width], SIMD[.float64, width]]:
    """Advance nonempty lanes and return old/new centered differences."""
    var d = (x - anchor) - offset
    # Compute the reciprocal independently of the loop-carried mean.
    var shift = d * (Float64(1) / Float64(n))
    offset += shift
    # The second factor is d*(n-1)/n. Reuse the mean shift and
    # avoid forming the unweighted square, which may overflow.
    m2 += d * (d - shift)
    return (d, d - shift)


@inline(.always)
def _join_moments[
    width: SIMDLength
](
    n: Int,
    m: Int,
    anchor: SIMD[.float64, width],
    mut offset: SIMD[.float64, width],
    mut m2: SIMD[.float64, width],
    other_anchor: SIMD[.float64, width],
    other_offset: SIMD[.float64, width],
    other_m2: SIMD[.float64, width],
) -> Tuple[SIMD[.float64, width], SIMD[.float64, width]]:
    """Join nonempty blocks and return both factors of the correction."""
    var d = (other_anchor - anchor) + (other_offset - offset)
    var fraction = Float64(m) / Float64(n + m)
    var scaled = d * (Float64(n) * fraction)
    offset += d * fraction
    m2 = (m2 + other_m2) + d * scaled
    return (d, scaled)


struct RunningStats(_MergeableStats):
    """Count, mean and centered sum of squares in constant space.

    Use the public operations to maintain invariants. Copies are independent.
    Every operation except bulk ingestion takes constant time.
    """

    var _count: Int
    var _anchor: Float64
    var _offset: Float64
    var _m2: Float64

    def __init__(out self):
        """Create an empty stream, the identity for merge."""
        self._count = 0
        self._anchor = 0
        self._offset = 0
        self._m2 = 0

    def reset(mut self):
        """Discard all observations and restore the empty state."""
        self = Self()

    def count(self) -> Int:
        """Return the exact number of observations, zero for an empty stream."""
        return self._count

    def _check(self, extra: Int = 0) raises StatisticsError:
        # Keep every denominator exactly representable in Float64.
        comptime limit = 1 << 53
        if (
            self._count < 0
            or self._count > limit
            or not isfinite(self._anchor + self._offset)
            or not isfinite(self._m2)
            or self._m2 < 0
            or (self._count <= 1 and (self._offset != 0 or self._m2 != 0))
            or (self._count == 0 and self._anchor != 0)
        ):
            raise StatisticsError.invalid_state
        if extra > limit - self._count:
            raise StatisticsError.count_overflow

    def mean(self) raises StatisticsError -> Float64:
        """Return the average, raising on invalid state or an empty stream."""
        self._check()
        if self._count == 0:
            raise StatisticsError.insufficient_samples
        return self._anchor + self._offset

    def population_variance(self) raises StatisticsError -> Float64:
        """Return M2/n. Raise on invalid state or empty input. One value gives zero.
        """
        self._check()
        if self._count == 0:
            raise StatisticsError.insufficient_samples
        return self._m2 / Float64(self._count)

    def sample_variance(self) raises StatisticsError -> Float64:
        """Return M2/(n-1). Raise on invalid state or fewer than two values."""
        self._check()
        if self._count < 2:
            raise StatisticsError.insufficient_samples
        return self._m2 / Float64(self._count - 1)

    def _commit(
        mut self, count: Int, offset: Float64, m2: Float64
    ) raises StatisticsError:
        if not isfinite(self._anchor + offset) or not isfinite(m2):
            raise StatisticsError.arithmetic_overflow
        self._count = count
        self._offset = offset
        self._m2 = m2

    def _push(mut self, x: Float64) raises StatisticsError:
        if not isfinite(x):
            raise StatisticsError.nonfinite_input
        if self._count == 0:
            self._count = 1
            self._anchor = x
            return
        var n = self._count + 1
        var offset = self._offset
        var m2 = self._m2
        _ = _advance(n, x, self._anchor, offset, m2)
        self._commit(n, offset, m2)

    def update(mut self, x: Float64) raises StatisticsError:
        """Add one finite value. Reject invalid state or count/moment overflow.
        """
        self._check(1)
        self._push(x)

    def _ordered(mut self, values: ImmSpan[Float64, _]) raises StatisticsError:
        """Continue the ordered recurrence in a private, disposable copy."""
        if not len(values):
            return
        var begin = 0
        if self._count == 0:
            self._push(values[0])
            begin = 1
        var valid = True
        var offset = self._offset
        var m2 = self._m2
        var n = self._count
        for x in values[begin:]:
            valid &= isfinite(x)
            n += 1
            _ = _advance(n, x, self._anchor, offset, m2)
        # A nonfinite offset or sum of squares cannot become finite again.
        if not valid:
            raise StatisticsError.nonfinite_input
        self._commit(n, offset, m2)

    def _lanes[
        width: Int
    ](mut self, values: ImmSpan[Float64, _]) raises StatisticsError:
        """Accumulate a nonempty whole number of vectors before merging."""
        # SAFETY: Complete groups only, with ordinary Float64 alignment.
        var src = values.unsafe_ptr()
        var anchor = src.unsafe_load[width=width](0)
        var valid = isfinite(anchor)
        var offset = SIMD[.float64, width](0)
        var m2 = SIMD[.float64, width](0)
        var n = 1
        for i in range(width, len(values), width):
            var x = src.unsafe_load[width=width](i)
            valid &= isfinite(x)
            n += 1
            _ = _advance(n, x, anchor, offset, m2)
        if not valid.reduce_and():
            raise StatisticsError.nonfinite_input
        var parts = Array[Self, width](fill=Self())
        comptime for j in range(width):
            parts[j]._anchor = anchor[j]
            parts[j]._commit(n, offset[j], m2[j])
        _merge_lanes[width, Self](self, parts)

    def update_all[
        width: Int = 1
    ](mut self, values: ImmSpan[Float64, _]) raises StatisticsError:
        """Append a borrowed finite span, ignoring empty input.

        Width one follows input order. Larger power-of-two widths merge
        independent lanes, changing rounding. O(n+1) work and O(width)
        scratch. Invalid state, nonfinite input or overflow rejects the
        whole batch. No sample storage or escaping references.
        """
        comptime assert width > 0 and (width & (width - 1)) == 0
        self._check(len(values))
        var result = self.copy()
        var begin = 0
        comptime if width > 1:
            if len(values) >= width:
                begin = len(values) - len(values) % width
                result._lanes[width](values[:begin])
        result._ordered(values[begin:])
        self = result^

    def merge(mut self, other: Self) raises StatisticsError:
        """Combine two streams, preserving other. Empty streams are identities.

        Reject invalid state, count overflow or nonfinite moments. Rounding
        depends on partitioning and merge order.
        """
        other._check()
        self._check(other._count)
        self._combine(other)

    def _combine(mut self, other: Self) raises StatisticsError:
        """Merge two validated states whose combined count fits."""
        if other._count == 0:
            return
        if self._count == 0:
            self = other.copy()
            return
        _ = self._join_nonempty(other)

    def _join_nonempty(
        mut self, other: Self
    ) raises StatisticsError -> Tuple[Float64, Float64]:
        var offset = self._offset
        var m2 = self._m2
        var delta = _join_moments(
            self._count,
            other._count,
            self._anchor,
            offset,
            m2,
            other._anchor,
            other._offset,
            other._m2,
        )
        self._commit(self._count + other._count, offset, m2)
        return delta
