"""Mergeable weighted mean and variance with nonnegative Float64 weights."""

from std.collections import ImmSpan
from std.math import isfinite
from .statistics import (
    StatisticsError,
    _check_stream_width,
    _merge_lanes,
    _MergeableStats,
)


@inline(.always)
def _join[
    width: SIMDLength
](
    mut mass: SIMD[.float64, width],
    mut anchor: SIMD[.float64, width],
    mut offset: SIMD[.float64, width],
    mut m2: SIMD[.float64, width],
    w: SIMD[.float64, width],
    x: SIMD[.float64, width],
    u: SIMD[.float64, width],
):
    """Add a group of weight w with mean x+u. Its own M2 is already included."""
    comptime V = SIMD[.float64, width]
    var total = mass + w
    # For active lanes adding no more than their existing mass, the
    # current anchor stays fixed. Handle swaps and zero weights together.
    var small = w
    var d = (x - anchor) + (u - offset)
    var denom = total
    var right = w.gt(mass)
    if (right | w.eq(0)).reduce_or():
        small = right.select(mass, w)
        d = small.eq(0).select(V(0), right.select(-d, d))
        anchor = right.select(x, anchor)
        offset = right.select(u, offset)
        denom = total.eq(0).select(V(1), total)
    var fraction = small / denom
    var shift = d * fraction
    # An extreme ratio can round to zero while the shift still fits.
    var tiny = small.gt(0) & fraction.lt(2.2250738585072014e-308)
    if tiny.reduce_or():
        shift = tiny.select((d * small) / denom, shift)
    offset += shift
    mass = total
    # Form neither d*d nor the product of the two weights.
    m2 += d * ((d * (V(1) - fraction)) * small)


struct WeightedStats(_MergeableStats):
    """Positive-row count, weight, mean and weighted population variance.

    Validate x and w before ignoring zero weight. No observations are
    retained. Copies are independent. Failure preserves the receiver.
    Constant time and space except update_all.
    """

    var _count: Int
    var _mass: Float64
    var _anchor: Float64
    var _offset: Float64
    var _m2: Float64

    def __init__(out self):
        """Start empty with weight zero."""
        self._count = 0
        self._mass = 0
        self._anchor = 0
        self._offset = 0
        self._m2 = 0

    def reset(mut self):
        """Discard the whole summary."""
        self = Self()

    def count(self) -> Int:
        """Return the number of positive-weight rows, initially zero."""
        return self._count

    def total_weight(self) -> Float64:
        """Return the accumulated weight, zero if empty."""
        return self._mass

    def _check(self) raises StatisticsError:
        if (
            self._count < 0
            or self._count > 1 << 53
            or not isfinite(self._mass)
            or self._mass < 0
            or not isfinite(self._anchor + self._offset)
            or not isfinite(self._m2)
            or self._m2 < 0
            or (self._count == 0) != (self._mass == 0)
            or (self._count == 0 and self._anchor != 0)
            or (self._count <= 1 and (self._offset != 0 or self._m2 != 0))
        ):
            raise StatisticsError.invalid_state

    def _ready(self) raises StatisticsError:
        self._check()
        if not self._count:
            raise StatisticsError.insufficient_samples

    def mean(self) raises StatisticsError -> Float64:
        """Return the weighted average. Require positive total weight."""
        self._ready()
        return self._anchor + self._offset

    def population_variance(self) raises StatisticsError -> Float64:
        """Divide weighted M2 by total weight. Require a finite result and positive weight.
        """
        self._ready()
        var value = self._m2 / self._mass
        if not isfinite(value):
            raise StatisticsError.arithmetic_overflow
        return value

    def _validate_result(self) raises StatisticsError:
        if self._count > 1 << 53:
            raise StatisticsError.count_overflow
        if (
            not isfinite(self._mass)
            or not isfinite(self._anchor + self._offset)
            or not isfinite(self._m2)
        ):
            raise StatisticsError.arithmetic_overflow

    def _push(mut self, x: Float64, w: Float64) raises StatisticsError:
        if not isfinite(x) or not isfinite(w):
            raise StatisticsError.nonfinite_input
        if w < 0:
            raise StatisticsError.invalid_weight
        if w > 0:
            self._count += 1
            _join(
                self._mass,
                self._anchor,
                self._offset,
                self._m2,
                w,
                x,
                Float64(0),
            )
            self._validate_result()

    def update(mut self, x: Float64, weight: Float64) raises StatisticsError:
        """Append one finite pair. Reject negative weights and count or moment overflow.
        """
        self._check()
        var s = self.copy()
        s._push(x, weight)
        self = s^

    def _combine(mut self, other: Self) raises StatisticsError:
        self._count += other._count
        self._m2 += other._m2
        _join(
            self._mass,
            self._anchor,
            self._offset,
            self._m2,
            other._mass,
            other._anchor,
            other._offset,
        )
        self._validate_result()

    def merge(mut self, other: Self) raises StatisticsError:
        """Add a borrowed summary. Empty streams are identities. Reject overflow.
        """
        self._check()
        other._check()
        var s = self.copy()
        s._combine(other)
        self = s^

    def _blocks[
        width: Int
    ](
        mut self, values: ImmSpan[Float64, _], weights: ImmSpan[Float64, _]
    ) raises StatisticsError:
        comptime V = SIMD[.float64, width]
        comptime I = SIMD[.int64, width]
        var mass = V(0)
        var anchor = V(0)
        var offset = V(0)
        var m2 = V(0)
        var n = I(0)
        comptime if width == 1:
            mass = self._mass
            anchor = self._anchor
            offset = self._offset
            m2 = self._m2
            n = Int64(self._count)
        var finite = SIMD[.bool, width](fill=True)
        var valid = finite
        # SAFETY: Equal lengths divisible by width. Read complete
        # groups inside both spans using only element alignment.
        var px = values.unsafe_ptr()
        var pw = weights.unsafe_ptr()
        for i in range(0, len(values), width):
            var x = px.unsafe_load[width=width](i)
            var w = pw.unsafe_load[width=width](i)
            finite &= isfinite(x) & isfinite(w)
            valid &= w.ge(0)
            n += w.gt(0).select(I(1), I(0))
            _join(mass, anchor, offset, m2, w, x, V(0))
        if not finite.reduce_and():
            raise StatisticsError.nonfinite_input
        if not valid.reduce_and():
            raise StatisticsError.invalid_weight
        var parts = Array[Self, width](fill=Self())
        comptime for j in range(width):
            parts[j]._count = Int(n[j])
            parts[j]._mass = mass[j]
            parts[j]._anchor = anchor[j]
            parts[j]._offset = offset[j]
            parts[j]._m2 = m2[j]
            parts[j]._validate_result()
        comptime if width == 1:
            self = parts[0].copy()
        else:
            _merge_lanes[width, Self](self, parts)

    def update_all[
        width: Int = 1
    ](
        mut self, values: ImmSpan[Float64, _], weights: ImmSpan[Float64, _]
    ) raises StatisticsError:
        """Append equal-length borrowed spans of finite pairs, ignoring zero weights.

        O(n+1) time and O(width) temporary storage. Empty spans are
        identities. Width one preserves order. Widths 2/4/8 merge lanes
        first, changing rounding. Reject negative weights and count,
        total weight or moment overflow for the entire batch.
        """
        _check_stream_width[width]()
        if len(values) != len(weights):
            raise StatisticsError.length_mismatch
        self._check()
        var s = self.copy()
        var end = len(values) - len(values) % width
        if end:
            s._blocks[width](values[:end], weights[:end])
        for i in range(end, len(values)):
            s._push(values[i], weights[i])
        self = s^
