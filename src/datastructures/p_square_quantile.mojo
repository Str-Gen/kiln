"""One-pass P² quantile estimates with five markers per independent stream."""

from std.math import isfinite
from .statistics import StatisticsError, _check_stream_width


struct PSquareQuantile[width: Int = 1](Copyable, Movable):
    """Estimate a common probability in 1/2/4/8 independent columns.

    Keep five ordered heights and positions per stream. The estimate
    is order-dependent and has no worst-case rank guarantee. Every
    operation takes O(width) time or less, with O(width) total space.
    Copies are independent. There is no merge operation.
    """

    comptime Row = SIMD[.float64, Self.width]

    var _p: Float64
    var _count: Int
    var _height: Array[Self.Row, 5]
    var _position: Array[Self.Row, 5]
    var _desired: Array[Float64, 3]

    def __init__(out self, p: Float64) raises StatisticsError:
        """Create empty streams. Require a finite probability strictly in (0, 1).
        """
        _check_stream_width[Self.width]()
        if not isfinite(p) or p <= 0 or p >= 1:
            raise StatisticsError.invalid_probability
        self._p = p
        self._count = 0
        self._height = Array[Self.Row, 5](fill=Self.Row(0))
        self._position = Array[Self.Row, 5](fill=Self.Row(0))
        self._desired = Array[Float64, 3](fill=0)
        self._start()

    def _start(mut self):
        for i in range(5):
            self._position[i] = Self.Row(Float64(i + 1))
        self._desired[0] = 1 + 2 * self._p
        self._desired[1] = 1 + 4 * self._p
        self._desired[2] = 3 + 2 * self._p

    def reset(mut self):
        """Restart with the same probability and no observations."""
        self._count = 0
        self._start()

    def probability(self) -> Float64:
        """Return the chosen probability, including during warm-up."""
        return self._p

    def count(self) -> Int:
        """Return the exact number of accepted rows, initially zero."""
        return self._count

    def estimate(self) raises StatisticsError -> Self.Row:
        """Require five rows. Return the third marker, initially the sample median.
        """
        if self._count < 5:
            raise StatisticsError.insufficient_samples
        return self._height[2]

    @inline(.always)
    def _adjust[index: Int](mut self):
        comptime V = Self.Row
        var here = self._position[index]
        var error = V(self._desired[index - 1]) - here
        var left = here - self._position[index - 1]
        var right = self._position[index + 1] - here
        var up = error.ge(1) & right.gt(1)
        var down = error.le(-1) & left.gt(1)
        var move = up | down
        if not move.reduce_or():
            return
        var lo = self._height[index - 1]
        var mid = self._height[index]
        var hi = self._height[index + 1]
        var direction = up.select(V(1), V(-1))
        var rise = (hi - mid) / right
        var fall = (mid - lo) / left
        var arc = mid + direction / (right + left) * (
            (direction + left) * rise + (right - direction) * fall
        )
        var line = up.select(mid + rise, mid - fall)
        if not isfinite(line).reduce_and():
            # Opposite extreme endpoints can overflow a difference.
            # A moving lane always has a gap >= 2 in its direction.
            var gap = up.select(right, left)
            var target = up.select(hi, lo)
            var safe = mid * (V(1) - V(1) / gap) + target / gap
            line = isfinite(line).select(line, safe)
        var next = (arc.gt(lo) & arc.lt(hi)).select(arc, line)
        self._height[index] = move.select(next, mid)
        self._position[index] = move.select(here + direction, here)

    def update(mut self, row: Self.Row) raises StatisticsError:
        """Append a finite row. Reject a bad column or count above 2^53 atomically.
        """
        if self._count >= 1 << 53:
            raise StatisticsError.count_overflow
        if not isfinite(row).reduce_and():
            raise StatisticsError.nonfinite_input
        if self._count < 5:
            # Insert the new values into the sorted prefix in each lane.
            var carry = row
            for i in range(self._count):
                var old = self._height[i]
                var earlier = carry.lt(old)
                self._height[i] = earlier.select(carry, old)
                carry = earlier.select(old, carry)
            self._height[self._count] = carry
            self._count += 1
            return
        self._count += 1
        self._height[0] = row.lt(self._height[0]).select(row, self._height[0])
        self._height[4] = row.gt(self._height[4]).select(row, self._height[4])
        self._position[4] = Self.Row(Float64(self._count))
        # Equal samples enter after all matching interior markers.
        comptime for i in range(1, 4):
            self._position[i] += row.lt(self._height[i]).select(
                Self.Row(1), Self.Row(0)
            )
        self._desired[0] += self._p / 2
        self._desired[1] += self._p
        self._desired[2] += (1 + self._p) / 2
        # The left neighbor must include this row's earlier corrections.
        comptime for index in range(1, 4):
            self._adjust[index]()
