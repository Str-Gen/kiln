"""Joint P² quantiles and adaptive cumulative histograms."""
from std.collections import ImmSpan
from std.math import isfinite
from std.sys import size_of
from .statistics import StatisticsError, _check_stream_width


def _targets[
    w: Int
](ps: ImmSpan[Float64, _]) raises StatisticsError -> List[Float64]:
    _check_stream_width[w]()
    if (
        len(ps) == 0
        or len(ps) > (Int.max // size_of[SIMD[DType.float64, w]]() - 3) // 2
    ):
        raise StatisticsError.invalid_probability
    var prev = Float64(0)
    var result = List[Float64](capacity=2 * len(ps) + 3)
    result.append(0)
    for p in ps:
        if not isfinite(p) or p <= prev or p >= 1:
            raise StatisticsError.invalid_probability
        result.append((prev + p) / 2)
        result.append(p)
        prev = p
    result.append((prev + 1) / 2)
    result.append(1)
    return result^


struct _Markers[width: Int](Copyable, Movable):
    comptime Row = SIMD[DType.float64, Self.width]
    var _fraction: List[Float64]
    var _desired: List[Float64]
    var _height: List[Self.Row]
    var _position: List[Self.Row]
    var _scratch: List[Self.Row]
    var _mass: Float64
    var _count: Int
    var _regular: Bool

    def __init__(out self, var targets: List[Float64], regular: Bool = False):
        var n = len(targets)
        self._fraction = targets^
        self._desired = List[Float64](length=n, fill=0)
        self._height = List[Self.Row](length=n, fill=Self.Row(0))
        self._position = List[Self.Row](length=n, fill=Self.Row(0))
        self._scratch = List[Self.Row](length=n, fill=Self.Row(0))
        self._regular = regular
        self._mass = 0
        self._count = 0
        self.reset()

    def reset(mut self):
        self._mass = 0
        self._count = 0
        var last = len(self._height) - 1
        for i in range(last + 1):
            self._desired[i] = (
                Float64(i + 1) if self._regular else 1
                + Float64(last) * self._fraction[i]
            )

    def _index(self, i: Int) raises StatisticsError -> Int:
        if i < 0 or i >= (len(self._height) - 3) // 2:
            raise StatisticsError.invalid_probability
        return i * 2 + 2

    def _require_ready(self) raises StatisticsError:
        if self._count < len(self._height):
            raise StatisticsError.insufficient_samples

    def _start(
        mut self, x: Self.Row, w: Self.Row, total: Float64
    ) raises StatisticsError:
        # Stable insertion moves heights and cumulative positions
        # together. Validate the new ranks before moving any height.
        var last = self._count
        var previous = Self.Row(0)
        for i in range(last):
            var shifted = x.lt(self._height[i])
            var pos = shifted.select(previous + w, self._position[i])
            if i > 0 and not pos.gt(self._scratch[i - 1]).reduce_and():
                raise StatisticsError.arithmetic_overflow
            self._scratch[i] = pos
            previous = self._position[i]
        if (
            last > 0
            and not Self.Row(total).gt(self._scratch[last - 1]).reduce_and()
        ):
            raise StatisticsError.arithmetic_overflow
        self._scratch[last] = Self.Row(total)
        var carry = x
        for i in range(last):
            var old = self._height[i]
            var earlier = x.lt(old)
            self._height[i] = earlier.select(carry, old)
            carry = earlier.select(old, carry)
        self._height[last] = carry
        swap(self._position, self._scratch)

    @inline(.always)
    def _adjust[weighted: Bool](mut self, i: Int, desired: Self.Row):
        comptime V = Self.Row
        var here = self._position[i]
        var error = desired - here
        var left = here - self._position[i - 1]
        var right = self._position[i + 1] - here
        var up = error.ge(1) & right.gt(1)
        var down = error.le(-1) & left.gt(1)
        comptime if weighted:
            # At large fractional ranks rounding can close a gap
            # even if the computed distance is greater than one.
            up &= (here + 1).lt(self._position[i + 1])
            down &= (here - 1).gt(self._position[i - 1])
        var move = up | down
        if not move.reduce_or():
            return
        var lo = self._height[i - 1]
        var mid = self._height[i]
        var hi = self._height[i + 1]
        var sign = up.select(V(1), V(-1))
        var rise = (hi - mid) / right
        var fall = (mid - lo) / left
        var arc = mid + sign / (left + right) * (
            (sign + left) * rise + (right - sign) * fall
        )
        var line = up.select(mid + rise, mid - fall)
        if not isfinite(line).reduce_and():
            # A subtraction can overflow for opposite extremes.
            # Only lanes moving over a gap larger than one use this.
            var gap = up.select(right, left)
            var target = up.select(hi, lo)
            var safe = mid * (V(1) - V(1) / gap) + target / gap
            line = isfinite(line).select(line, safe)
        var height = (arc.gt(lo) & arc.lt(hi)).select(arc, line)
        height = height.lt(lo).select(lo, height)
        height = height.gt(hi).select(hi, height)
        self._height[i] = move.select(height, mid)
        self._position[i] = move.select(here + sign, here)

    def update[
        weighted: Bool
    ](mut self, row: Self.Row, weight: Float64) raises StatisticsError:
        if not isfinite(row).reduce_and() or not isfinite(weight):
            raise StatisticsError.nonfinite_input
        if weight < 0:
            raise StatisticsError.invalid_weight
        if weight == 0:
            return
        if self._count >= 1 << 53:
            raise StatisticsError.count_overflow
        var total = self._mass + weight
        comptime limit = Float64(9007199254740992)
        if total <= self._mass or total > limit:
            raise StatisticsError.arithmetic_overflow
        # A sum just over 2**53 may round back to that limit.
        # Subtract the larger term first so the remaining room is exact.
        if total == limit and min(self._mass, weight) > limit - max(
            self._mass, weight
        ):
            raise StatisticsError.arithmetic_overflow
        comptime V = Self.Row
        var last = len(self._height) - 1
        if self._count <= last:
            self._start(row, V(weight), total)
        else:
            var minimum = row.lt(self._height[0])
            comptime if weighted:
                # A fractional increment can make adjacent positions
                # coincide. Do not publish partially updated columns.
                self._scratch[0] = minimum.select(V(weight), self._position[0])
                for i in range(1, last):
                    var shifted = row.lt(self._height[i])
                    var pos = self._position[i]
                    var next = shifted.select(pos + weight, pos)
                    if not next.gt(self._scratch[i - 1]).reduce_and():
                        raise StatisticsError.arithmetic_overflow
                    self._scratch[i] = next
                if not V(total).gt(self._scratch[last - 1]).reduce_and():
                    raise StatisticsError.arithmetic_overflow
                self._scratch[last] = V(total)
                swap(self._position, self._scratch)
            else:
                # Exact integral ranks cannot collide up to 2**53.
                self._position[last] = V(total)
                for i in range(1, last):
                    var shifted = row.lt(self._height[i])
                    self._position[i] += shifted.select(V(1), V(0))
                    self._desired[i] += self._fraction[i]
            self._height[0] = minimum.select(row, self._height[0])
            self._height[last] = row.gt(self._height[last]).select(
                row, self._height[last]
            )
            # Corrections are left-to-right. The previous neighbor
            # already includes its correction for the incoming row.
            for i in range(1, last):
                var desired: V
                comptime if weighted:
                    var first = self._position[0]
                    desired = (V(total) - first) * self._fraction[i] + first
                else:
                    desired = V(self._desired[i])
                self._adjust[weighted](i, desired)
        self._mass = total
        self._count += 1


struct PSquareQuantiles[width: Int = 1](Copyable, Movable, Sized):
    """Estimate several quantiles with one shared marker sequence.

    Use one column per SIMD lane. Copies are independent. Reset,
    storage and updates cost O(k*width) for k markers. Queries
    return owned values. No merge or worst-case rank guarantee.
    See docs/quantile-markers.md.
    """

    comptime Row = SIMD[DType.float64, Self.width]
    var _core: _Markers[Self.width]

    def __init__(
        out self, probabilities: ImmSpan[Float64, _]
    ) raises StatisticsError:
        """Copy r positive increasing probabilities below 1. Use 2r+3 markers.
        """
        self._core = _Markers[Self.width](_targets[Self.width](probabilities))

    def __len__(self) -> Int:
        """Return the number of requested probabilities."""
        return (len(self._core._height) - 3) // 2

    def probability(self, i: Int = 0) raises StatisticsError -> Float64:
        """Return requested probability i, including during startup."""
        return self._core._fraction[self._core._index(i)]

    def estimate(self, i: Int = 0) raises StatisticsError -> Self.Row:
        """Return the principal marker for probability i after startup."""
        var j = self._core._index(i)
        self._core._require_ready()
        return self._core._height[j]

    def count(self) -> Int:
        """Return the number of positive-weight observations."""
        return self._core._count

    def ready(self) -> Bool:
        """Return whether every marker has been initialized."""
        return self.count() >= len(self._core._height)

    def reset(mut self):
        """Discard the stream while retaining the configuration."""
        self._core.reset()

    def update(mut self, row: Self.Row) raises StatisticsError:
        """Add one finite row atomically across columns."""
        self._core.update[False](row, 1)


struct WeightedPSquareQuantiles[width: Int = 1](Copyable, Movable, Sized):
    """Estimate several quantiles with one shared marker sequence.

    Use one column per SIMD lane. Copies are independent. Reset,
    storage and updates cost O(k*width) for k markers. Queries
    return owned values. No merge or worst-case rank guarantee.
    See docs/quantile-markers.md.
    """

    comptime Row = SIMD[DType.float64, Self.width]
    var _core: _Markers[Self.width]

    def __init__(out self, probability: Float64) raises StatisticsError:
        """Track a single probability in (0,1) using five markers."""
        var p = [probability]
        self._core = _Markers[Self.width](_targets[Self.width](p))

    def total_weight(self) -> Float64:
        """Return accumulated positive mass."""
        return self._core._mass

    def __init__(
        out self, probabilities: ImmSpan[Float64, _]
    ) raises StatisticsError:
        """Copy r positive increasing probabilities below 1. Use 2r+3 markers.
        """
        self._core = _Markers[Self.width](_targets[Self.width](probabilities))

    def __len__(self) -> Int:
        """Return the number of requested probabilities."""
        return (len(self._core._height) - 3) // 2

    def probability(self, i: Int = 0) raises StatisticsError -> Float64:
        """Return requested probability i, including during startup."""
        return self._core._fraction[self._core._index(i)]

    def estimate(self, i: Int = 0) raises StatisticsError -> Self.Row:
        """Return the principal marker for probability i after startup."""
        var j = self._core._index(i)
        self._core._require_ready()
        return self._core._height[j]

    def count(self) -> Int:
        """Return the number of positive-weight observations."""
        return self._core._count

    def ready(self) -> Bool:
        """Return whether every marker has been initialized."""
        return self.count() >= len(self._core._height)

    def reset(mut self):
        """Discard the stream while retaining the configuration."""
        self._core.reset()

    def update(mut self, row: Self.Row, weight: Float64) raises StatisticsError:
        """Add a finite row with shared nonnegative weight. Ignore zero mass.

        Check rank separation before committing. Weight sets the rank
        increment. Each interior marker moves by at most one unit per row.
        """
        self._core.update[True](row, weight)


struct PSquareCDF[width: Int = 1](Copyable, Movable, Sized):
    """Estimate cumulative mass at adaptive boundaries.

    Use one column per SIMD lane. Copies are independent. Reset,
    storage and updates cost O(k*width) for k markers. Queries
    return owned values. No merge or worst-case rank guarantee.
    See docs/quantile-markers.md.
    """

    comptime Row = SIMD[DType.float64, Self.width]
    var _core: _Markers[Self.width]

    def __init__(out self, cells: Int) raises StatisticsError:
        """Track cells+1 heights including both endpoints. Require cells>=1."""
        _check_stream_width[Self.width]()
        if cells < 1 or cells >= Int.max // size_of[Self.Row]():
            raise StatisticsError.invalid_window
        var targets = List[Float64](capacity=cells + 1)
        for i in range(cells + 1):
            targets.append(Float64(i) / Float64(cells))
        self._core = _Markers[Self.width](targets^, True)

    def __len__(self) -> Int:
        """Return the number of boundary points."""
        return len(self._core._height)

    def point(self, i: Int) raises StatisticsError -> Tuple[Self.Row, Self.Row]:
        """Return height and cumulative position divided by count at index i."""
        if i < 0 or i >= len(self):
            raise StatisticsError.invalid_probability
        self._core._require_ready()
        return (
            self._core._height[i],
            self._core._position[i] / Float64(self.count()),
        )

    def count(self) -> Int:
        """Return the number of positive-weight observations."""
        return self._core._count

    def ready(self) -> Bool:
        """Return whether every marker has been initialized."""
        return self.count() >= len(self._core._height)

    def reset(mut self):
        """Discard the stream while retaining the configuration."""
        self._core.reset()

    def update(mut self, row: Self.Row) raises StatisticsError:
        """Add one finite row atomically across columns."""
        self._core.update[False](row, 1)
