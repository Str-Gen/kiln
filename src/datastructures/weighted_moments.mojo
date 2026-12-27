"""Paired and higher weighted moments over finite binary64 observations."""

from std.collections import ImmSpan
from std.math import isfinite, sqrt
from ._compensated import _Compensated, _LaneTotals
from .sample_statistics import _correlation_limit
from .statistics import StatisticsError, _check_stream_width
from .weighted_stats import WeightedStats


@inline(.always)
def _gap(a: WeightedStats, b: WeightedStats) -> Float64:
    # Preserve the movement of each mean around a large fixed offset.
    return (b._anchor - a._anchor) + (b._offset - a._offset)


@inline(.always)
def _check_weight(w: Float64) raises StatisticsError:
    if not isfinite(w):
        raise StatisticsError.nonfinite_input
    if w < 0:
        raise StatisticsError.invalid_weight


@inline(.always)
def _center[
    w: Int
](
    values: SIMD[DType.float64, w],
    weights: SIMD[DType.float64, w],
    summary: WeightedStats,
) -> SIMD[DType.float64, w]:
    var diff = (values - summary._anchor) - summary._offset
    return weights.gt(0).select(diff, SIMD[DType.float64, w](0))


struct WeightedPairedStats(Copyable, Movable):
    """Weighted marginal moments and a centered cross product.

    Own the two summaries. Use constant space except for batch scratch.
    Count positive rows. Updates and merges commit only on success.
    """

    var _x: WeightedStats
    var _y: WeightedStats
    var _cross: Float64

    def __init__(out self):
        """Start with two empty marginal summaries."""
        self._x = WeightedStats()
        self._y = WeightedStats()
        self._cross = 0

    def reset(mut self):
        """Return to the empty state."""
        self = Self()

    def count(self) -> Int:
        """Return the number of positive-weight pairs."""
        return self._x.count()

    def total_weight(self) -> Float64:
        """Return the accumulated weight."""
        return self._x.total_weight()

    def x_stats(self) -> WeightedStats:
        """Return an independent copy of the first marginal."""
        return self._x.copy()

    def y_stats(self) -> WeightedStats:
        """Return an independent copy of the second marginal."""
        return self._y.copy()

    def population_covariance(self) raises StatisticsError -> Float64:
        """Divide the centered product by positive total weight."""
        self._x._ready()
        var value = self._cross / self._x._mass
        if not isfinite(value):
            raise StatisticsError.arithmetic_overflow
        return value

    def correlation(self) raises StatisticsError -> Float64:
        """Require two or more positive rows and two nonconstant columns."""
        if self.count() < 2:
            raise StatisticsError.insufficient_samples
        if self._x._m2 == 0 or self._y._m2 == 0:
            raise StatisticsError.constant_sample
        var value = self._cross / (sqrt(self._x._m2) * sqrt(self._y._m2))
        if not isfinite(value):
            raise StatisticsError.arithmetic_overflow
        return _correlation_limit(value)

    def update(
        mut self, x: Float64, y: Float64, weight: Float64
    ) raises StatisticsError:
        """Append a finite pair with nonnegative weight. Ignore zero weight."""
        var combined = self.copy()
        combined._x._push(x, weight)
        combined._y._push(y, weight)
        if weight > 0 and self.count():
            var a = self.total_weight()
            var scale = min(a, weight) * (
                max(a, weight) / combined.total_weight()
            )
            var dx = (x - self._x._anchor) - self._x._offset
            var dy = (y - self._y._anchor) - self._y._offset
            combined._cross += dx * (dy * scale)
            if not isfinite(combined._cross):
                raise StatisticsError.arithmetic_overflow
        self = combined^

    def update_all[
        width: Int = 1
    ](
        mut self,
        x: ImmSpan[Float64, _],
        y: ImmSpan[Float64, _],
        weights: ImmSpan[Float64, _],
    ) raises StatisticsError:
        """Merge a checked batch atomically. Use O(n) work and O(width) scratch.

        Require equal lengths. Compute both marginal summaries before the
        centered product pass. Width 1, 2, 4 or 8 controls reduction order.
        """
        _check_stream_width[width]()
        if len(x) != len(y) or len(x) != len(weights):
            raise StatisticsError.length_mismatch
        var batch = Self()
        batch._x.update_all[width](x, weights)
        batch._y.update_all[width](y, weights)
        var terms = _LaneTotals[width]()
        var end = len(x) - len(x) % width
        for i in range(0, end, width):
            # SAFETY: all three spans have the same validated length.
            # Only complete groups contained in [0,end) reach this loop.
            var w = weights.unsafe_ptr().unsafe_load[width=width](i)
            var dx = _center[width](
                x.unsafe_ptr().unsafe_load[width=width](i), w, batch._x
            )
            var dy = _center[width](
                y.unsafe_ptr().unsafe_load[width=width](i), w, batch._y
            )
            terms.add(dx * (dy * w))
        var cross = _Compensated()
        terms.merge_into(cross)
        for i in range(end, len(x)):
            var dx = _center[1](x[i], weights[i], batch._x)
            var dy = _center[1](y[i], weights[i], batch._y)
            cross.add(dx * (dy * weights[i]))
        batch._cross = cross.value()
        if not isfinite(batch._cross):
            raise StatisticsError.arithmetic_overflow
        self.merge(batch)

    def merge(mut self, other: Self) raises StatisticsError:
        """Combine two populations. Either empty population is an identity."""
        if other.count() == 0:
            return
        if self.count() == 0:
            self = other.copy()
            return
        var a = self.total_weight()
        var b = other.total_weight()
        var dx = _gap(self._x, other._x)
        var dy = _gap(self._y, other._y)
        var combined = self.copy()
        combined._x._combine(other._x)
        combined._y._combine(other._y)
        var scale = min(a, b) * (max(a, b) / combined.total_weight())
        combined._cross += other._cross + dx * (dy * scale)
        if not isfinite(combined._cross):
            raise StatisticsError.arithmetic_overflow
        self = combined^


@inline(.always)
def _power[
    degree: Int, w: Int
](x: SIMD[DType.float64, w]) -> SIMD[DType.float64, w]:
    comptime if degree == 0:
        return SIMD[DType.float64, w](1)
    elif degree == 1:
        return x
    else:
        var half = _power[degree // 2, w](x)
        comptime if degree % 2 == 0:
            return half * half
        else:
            return half * half * x


@inline(.always)
def _terms[
    degree: Int, w: Int
](
    x: SIMD[DType.float64, w], weights: SIMD[DType.float64, w], total: Float64
) raises StatisticsError -> SIMD[DType.float64, w]:
    var base = weights.gt(0).select(x, SIMD[DType.float64, w](0))
    var powers = _power[degree, w](base)
    if not isfinite(powers).reduce_and():
        raise StatisticsError.arithmetic_overflow
    var fraction = weights / total
    var small = (
        weights.gt(0) & fraction.lt(2.2250738585072014e-308) & abs(powers).gt(1)
    )
    var product = fraction * powers
    if small.reduce_or():
        var scaled = weights.le(1).select(
            (powers * weights) / total, (powers / total) * weights
        )
        product = small.select(scaled, product)
    return product


def weighted_moment[
    degree: Int, width: Int = 1
](
    values: ImmSpan[Float64, _], weights: ImmSpan[Float64, _]
) raises StatisticsError -> Float64:
    """Return the weighted raw moment of static degree 0 through 32.

    Require equal lengths, finite samples, nonnegative finite weights
    of finite positive sum and finite powers on positive-weight rows.
    Ignore zero weight. Use two passes with compensated sums. Width
    1, 2, 4 or 8 changes the reduction order. O(n) time at fixed
    degree and O(width) scratch. No input references escape.
    """
    comptime assert degree >= 0 and degree <= 32, "invalid raw moment degree"
    _check_stream_width[width]()
    if len(values) != len(weights):
        raise StatisticsError.length_mismatch
    var n = len(values)
    var end = n - n % width
    var xs = values.unsafe_ptr()
    var ws = weights.unsafe_ptr()
    var sums = _LaneTotals[width]()
    for i in range(0, end, width):
        # SAFETY: two spans of length n, full blocks end at end <= n.
        var x = xs.unsafe_load[width=width](i)
        var w = ws.unsafe_load[width=width](i)
        if not (isfinite(x) & isfinite(w)).reduce_and():
            raise StatisticsError.nonfinite_input
        if w.lt(0).reduce_or():
            raise StatisticsError.invalid_weight
        sums.add(w)
    var mass = _Compensated()
    sums.merge_into(mass)
    for i in range(end, n):
        if not isfinite(values[i]):
            raise StatisticsError.nonfinite_input
        _check_weight(weights[i])
        mass.add(weights[i])
    var total = mass.value()
    if not isfinite(total):
        raise StatisticsError.arithmetic_overflow
    if total == 0:
        raise StatisticsError.insufficient_samples
    comptime if degree == 0:
        return 1
    else:
        var terms = _LaneTotals[width]()
        for i in range(0, end, width):
            # SAFETY: same full blocks as in the validation pass.
            var x = xs.unsafe_load[width=width](i)
            var w = ws.unsafe_load[width=width](i)
            terms.add(_terms[degree, width](x, w, total))
        var answer = _Compensated()
        terms.merge_into(answer)
        for i in range(end, n):
            answer.add(_terms[degree, 1](values[i], weights[i], total))
        if not isfinite(answer.value()):
            raise StatisticsError.arithmetic_overflow
        return answer.value()


struct WeightedShape(Copyable, Movable):
    """Mergeable weighted central moments through degree four.

    Use a shifted mean and centered sums. Scalar calls use O(1)
    work and space. Copies are independent. See docs/weighted-moments.md.
    """

    var _stats: WeightedStats
    var _m3: Float64
    var _m4: Float64

    def __init__(out self):
        """Construct an empty summary."""
        self._stats = WeightedStats()
        self._m3 = 0
        self._m4 = 0

    def reset(mut self):
        """Discard all observations."""
        self = Self()

    def count(self) -> Int:
        """Return the number of positive-weight rows."""
        return self._stats.count()

    def total_weight(self) -> Float64:
        """Return the accumulated weight."""
        return self._stats.total_weight()

    def stats(self) -> WeightedStats:
        """Return an independent copy of the low-order statistics."""
        return self._stats.copy()

    def central_moment[degree: Int](self) raises StatisticsError -> Float64:
        """Divide a centered sum of order 2, 3 or 4 by total weight."""
        comptime assert degree in (2, 3, 4), "invalid central moment degree"
        self._stats._ready()
        comptime if degree == 2:
            return self._stats.population_variance()
        else:
            var result = (
                self._m3 if degree == 3 else self._m4
            ) / self.total_weight()
            if not isfinite(result):
                raise StatisticsError.arithmetic_overflow
            return result

    def _require_spread(self) raises StatisticsError:
        self._stats._ready()
        if self._stats._m2 == 0:
            raise StatisticsError.constant_sample

    def skewness(self) raises StatisticsError -> Float64:
        """Return the third standardized population moment. Require spread."""
        self._require_spread()
        var m2 = self._stats._m2
        var result = (self._m3 / m2) * (sqrt(self.total_weight()) / sqrt(m2))
        if not isfinite(result):
            raise StatisticsError.arithmetic_overflow
        return result

    def excess_kurtosis(self) raises StatisticsError -> Float64:
        """Return the fourth standardized moment minus three. Require spread."""
        self._require_spread()
        var m2 = self._stats._m2
        var result = (self._m4 / m2) * (self.total_weight() / m2) - 3
        if not isfinite(result):
            raise StatisticsError.arithmetic_overflow
        return result

    def update(mut self, x: Float64, weight: Float64) raises StatisticsError:
        """Accept a finite observation with nonnegative weight atomically."""
        var result = self.copy()
        result._stats._push(x, weight)
        if weight > 0 and self.count():
            var d = (x - self._stats._anchor) - self._stats._offset
            var a = self.total_weight()
            var da = -d * (weight / result.total_weight())
            var db = d * (a / result.total_weight())
            var a2 = self._stats._m2
            var sa = da * (a * da)
            var sb = db * (weight * db)
            result._m3 += da * (3 * a2 + sa) + db * sb
            result._m4 += da * (4 * self._m3 + da * (6 * a2 + sa)) + db * (
                db * sb
            )
            result._check_shape()
        self = result^

    def _check_shape(self) raises StatisticsError:
        if (
            not isfinite(self._m3)
            or not isfinite(self._m4)
            or self._m4 < 0
            or (self._m4 == 0 and self._stats._m2 > 0)
        ):
            raise StatisticsError.arithmetic_overflow

    def update_all[
        width: Int = 1
    ](
        mut self, x: ImmSpan[Float64, _], weights: ImmSpan[Float64, _]
    ) raises StatisticsError:
        """Merge an equal-length batch using two passes and O(width) scratch.

        Use width 1, 2, 4 or 8. Validate before computing higher terms.
        Failure leaves the original summary unchanged. O(n) time.
        """
        _check_stream_width[width]()
        var batch = Self()
        batch._stats.update_all[width](x, weights)
        var cubes = _LaneTotals[width]()
        var fourth = _LaneTotals[width]()
        var end = len(x) - len(x) % width
        for i in range(0, end, width):
            # SAFETY: update_all checked equal lengths. Read complete
            # groups in [0,end), then process the remainder separately.
            var w = weights.unsafe_ptr().unsafe_load[width=width](i)
            var d = _center[width](
                x.unsafe_ptr().unsafe_load[width=width](i), w, batch._stats
            )
            var third = d * (d * (d * w))
            cubes.add(third)
            fourth.add(third * d)
        var m3 = _Compensated()
        var m4 = _Compensated()
        cubes.merge_into(m3)
        fourth.merge_into(m4)
        for i in range(end, len(x)):
            var d = _center[1](x[i], weights[i], batch._stats)
            var third = d * (d * (d * weights[i]))
            m3.add(third)
            m4.add(third * d)
        batch._m3 = m3.value()
        batch._m4 = m4.value()
        batch._check_shape()
        self.merge(batch)

    def merge(mut self, other: Self) raises StatisticsError:
        """Combine populations by shifting each set of moments to a common mean.
        """
        if other.count() == 0:
            return
        if self.count() == 0:
            self = other.copy()
            return
        var a = self.total_weight()
        var b = other.total_weight()
        var d = _gap(self._stats, other._stats)
        var result = self.copy()
        result._stats._combine(other._stats)
        var da = -d * (b / result.total_weight())
        var db = d * (a / result.total_weight())
        var a2 = self._stats._m2
        var b2 = other._stats._m2
        # Expand (x - old_mean + shift)^k for each population.
        var sa = da * (a * da)
        var sb = db * (b * db)
        result._m3 += other._m3 + da * (3 * a2 + sa) + db * (3 * b2 + sb)
        result._m4 += (
            other._m4
            + da * (4 * self._m3 + da * (6 * a2 + sa))
            + db * (4 * other._m3 + db * (6 * b2 + sb))
        )
        result._check_shape()
        self = result^
