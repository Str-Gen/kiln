"""Mergeable centered moments for two finite Float64 streams."""

from std.collections import ImmSpan
from std.math import isfinite, sqrt
from .statistics import (
    RunningStats,
    StatisticsError,
    _advance,
    _check_stream_width,
    _merge_lanes,
    _MergeableStats,
)
from .sample_statistics import _correlation_limit


struct PairedStats(_MergeableStats):
    """Own two marginal summaries and a centered cross product.

    Each operation takes constant time and space except update_all.
    Failures preserve the receiver. Copies and returned marginals are
    independent. See docs/streaming-summaries.md for rounding limits.
    """

    var _x: RunningStats
    var _y: RunningStats
    var _xy: Float64

    def __init__(out self):
        """Start empty. The empty stream is the identity for merge."""
        self._x = RunningStats()
        self._y = RunningStats()
        self._xy = 0

    def reset(mut self):
        """Drop all observations."""
        self = Self()

    def count(self) -> Int:
        """Return the number of pairs, zero initially."""
        return self._x.count()

    def x_stats(self) -> RunningStats:
        """Copy the first marginal, including the empty state."""
        return self._x.copy()

    def y_stats(self) -> RunningStats:
        """Copy the second marginal, including the empty state."""
        return self._y.copy()

    def _check(self, extra: Int = 0) raises StatisticsError:
        self._x._check(extra)
        self._y._check(extra)
        if (
            self.count() != self._y.count()
            or not isfinite(self._xy)
            or (self.count() <= 1 and self._xy != 0)
        ):
            raise StatisticsError.invalid_state

    def population_covariance(self) raises StatisticsError -> Float64:
        """Divide the centered product by n. Require at least one pair."""
        self._check()
        if self.count() == 0:
            raise StatisticsError.insufficient_samples
        return self._xy / Float64(self.count())

    def sample_covariance(self) raises StatisticsError -> Float64:
        """Divide the centered product by n-1. Require at least two pairs."""
        self._check()
        if self.count() < 2:
            raise StatisticsError.insufficient_samples
        return self._xy / Float64(self.count() - 1)

    def correlation(self) raises StatisticsError -> Float64:
        """Return Pearson r in [-1, 1]. Require n>=2 and two positive M2s."""
        self._check()
        if self.count() < 2:
            raise StatisticsError.insufficient_samples
        if self._x._m2 == 0 or self._y._m2 == 0:
            raise StatisticsError.constant_sample
        # Square roots first so the unscaled product need not fit.
        return _correlation_limit(
            self._xy / (sqrt(self._x._m2) * sqrt(self._y._m2))
        )

    def _commit(
        mut self,
        n: Int,
        u: Float64,
        v: Float64,
        xx: Float64,
        yy: Float64,
        xy: Float64,
    ) raises StatisticsError:
        if not isfinite(xy):
            raise StatisticsError.arithmetic_overflow
        self._x._commit(n, u, xx)
        self._y._commit(n, v, yy)
        self._xy = xy

    @inline(.always)
    def _push(mut self, x: Float64, y: Float64) raises StatisticsError:
        if not isfinite(x) or not isfinite(y):
            raise StatisticsError.nonfinite_input
        if self.count() == 0:
            self._x._push(x)
            self._y._push(y)
            return
        var n = self.count() + 1
        var u = self._x._offset
        var v = self._y._offset
        var xx = self._x._m2
        var yy = self._y._m2
        var da = _advance(n, x, self._x._anchor, u, xx)
        var db = _advance(n, y, self._y._anchor, v, yy)
        self._commit(n, u, v, xx, yy, self._xy + da[0] * db[1])

    def update(mut self, x: Float64, y: Float64) raises StatisticsError:
        """Append one finite pair. Reject count or moment overflow."""
        self._check(1)
        var s = self.copy()
        s._push(x, y)
        self = s^

    def merge(mut self, other: Self) raises StatisticsError:
        """Add a borrowed stream, checking counts and representability."""
        other._check()
        self._check(other.count())
        var s = self.copy()
        s._combine(other)
        self = s^

    def _combine(mut self, other: Self) raises StatisticsError:
        if not other.count():
            return
        if not self.count():
            self = other.copy()
            return
        var x = self._x._join_nonempty(other._x)
        var y = self._y._join_nonempty(other._y)
        self._xy = (self._xy + other._xy) + x[0] * y[1]
        if not isfinite(self._xy):
            raise StatisticsError.arithmetic_overflow

    def _blocks[
        width: Int
    ](
        mut self, x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
    ) raises StatisticsError:
        """Accumulate nonempty whole vectors on a disposable copy."""
        comptime V = SIMD[.float64, width]
        # SAFETY: Both spans have equal length divisible by width. Only
        # complete groups are read, with ordinary Float64 alignment.
        var px = x.unsafe_ptr()
        var py = y.unsafe_ptr()
        var ax = px.unsafe_load[width=width](0)
        var ay = py.unsafe_load[width=width](0)
        var valid = isfinite(ax) & isfinite(ay)
        var u = V(0)
        var v = V(0)
        var xx = V(0)
        var yy = V(0)
        var xy = V(0)
        var n = 1
        var begin = Int(width)
        comptime if width == 1:
            if self.count():
                begin = 0
                ax = self._x._anchor
                ay = self._y._anchor
                u = self._x._offset
                v = self._y._offset
                xx = self._x._m2
                yy = self._y._m2
                xy = self._xy
                n = self.count()
        for i in range(begin, len(x), width):
            var a = px.unsafe_load[width=width](i)
            var b = py.unsafe_load[width=width](i)
            valid &= isfinite(a) & isfinite(b)
            n += 1
            var da = _advance(n, a, ax, u, xx)
            var db = _advance(n, b, ay, v, yy)
            xy += da[0] * db[1]
        if not valid.reduce_and():
            raise StatisticsError.nonfinite_input
        comptime if width == 1:
            self._x._anchor = ax[0]
            self._y._anchor = ay[0]
            self._commit(n, u[0], v[0], xx[0], yy[0], xy[0])
        else:
            var parts = Array[Self, width](fill=Self())
            comptime for j in range(width):
                parts[j]._x._anchor = ax[j]
                parts[j]._y._anchor = ay[j]
                parts[j]._commit(n, u[j], v[j], xx[j], yy[j], xy[j])
            _merge_lanes[width, Self](self, parts)

    def update_all[
        width: Int = 1
    ](
        mut self, x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
    ) raises StatisticsError:
        """Append equally long borrowed spans. Empty spans do nothing.

        O(n+1) time and O(width) temporary storage. Width one preserves
        input order. Widths 2/4/8 merge independent lanes before the
        scalar tail and may change rounding. Reject the entire batch on
        nonfinite input or count/moment overflow.
        """
        _check_stream_width[width]()
        if len(x) != len(y):
            raise StatisticsError.length_mismatch
        self._check(len(x))
        var s = self.copy()
        var end = len(x) - len(x) % width
        if end:
            s._blocks[width](x[:end], y[:end])
        for i in range(end, len(x)):
            s._push(x[i], y[i])
        self = s^
