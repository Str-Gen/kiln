"""Regular binary64 axes and dense, checked frequency counts."""

from std.collections import ImmSpan
from std.math import isfinite, min, nextafter
from std.sys import size_of


struct RegularAxis(ImplicitlyCopyable, Sized):
    """Fixed [low, high) axis. O(1) space and copy. See docs/histogram.md."""

    var _bins: Int
    var _low: Float64
    var _high: Float64
    var _extent: Float64

    def __init__(out self, bins: Int, low: Float64, high: Float64) raises:
        """Check finite increasing bounds, resolution and layout in O(1)."""
        if (
            bins < 1
            or bins > (1 << 53)
            or bins > Int.max // size_of[UInt64]() - 2
        ):
            raise Error("unrepresentable histogram size")
        var extent = high - low
        if not (
            isfinite(low) and isfinite(high) and isfinite(extent) and low < high
        ):
            raise Error("expected a finite positive axis range")
        var spacing = max(
            nextafter(low, high) - low, high - nextafter(high, low)
        )
        # Dividing the extent by bins first could round a subnormal width up.
        if Float64(bins) > extent / spacing:
            raise Error("axis resolution is too fine for Float64")
        self._bins = bins
        self._low = low
        self._high = high
        self._extent = extent

    def __len__(self) -> Int:
        """Return the number of regular bins in O(1)."""
        return self._bins

    def _slot(self, x: Float64) -> Int:
        if x < self._low:
            return self._bins
        if not x < self._high:
            return self._bins + 1
        var position = (x - self._low) / self._extent
        return min(Int(position * Float64(self._bins)), self._bins - 1)

    def _slots[
        width: Int, //
    ](self, x: SIMD[.float64, width]) -> SIMD[.int64, width]:
        # Substitute low for all flow lanes before converting to integers.
        var low = type_of(x)(self._low)
        var inside = x.ge(low) & x.lt(self._high)
        var position = (inside.select(x, low) - low) / self._extent
        var indices = (position * Float64(self._bins)).cast[.int64]()
        var bins = SIMD[.int64, width](Int64(self._bins))
        var flow = x.lt(low).select(bins, bins + 1)
        return inside.select(min(indices, bins - 1), flow)

    def index(self, x: Float64) -> Optional[Int]:
        """Classify in O(1). Outliers, infinities and NaN give None.

        Interior indices truncate the rounded normalized coordinate times B.
        Direct endpoint comparisons and clamping enforce [low, high).
        """
        var slot = self._slot(x)
        if slot >= self._bins:
            return None
        return slot


struct RegularHistogram(Copyable, Movable, Sized):
    """Own B regular counts and two flow counts. Independent O(B) copies.

    All counts are UInt64. Operations return values and expose no borrows.
    The final two private slots count underflow and overflow, respectively.
    """

    var _axis: RegularAxis
    var _counts: List[UInt64]

    def __init__(out self, bins: Int, low: Float64, high: Float64) raises:
        """Validate as RegularAxis and zero all counts in O(B) time and space.
        """
        self._axis = RegularAxis(bins, low, high)
        self._counts = List[UInt64](length=bins + 2, fill=0)

    def __len__(self) -> Int:
        """Return the fixed number of regular bins in O(1)."""
        return len(self._axis)

    def __getitem__(self, i: Int) raises -> UInt64:
        """Read a regular count in O(1). Raise unless 0 <= i < len(self)."""
        if i < 0 or i >= len(self):
            raise Error("regular bin index out of bounds")
        return self._counts[i]

    def underflow(self) -> UInt64:
        """Return the count below low, including negative infinity, in O(1)."""
        return self._counts[len(self)]

    def overflow(self) -> UInt64:
        """Return the count at or above high, plus NaN, in O(1)."""
        return self._counts[len(self) + 1]

    def fill(mut self, x: Float64, count: UInt64 = 1) raises:
        """Add count to one slot in O(1). Overflow raises before mutation."""
        self._increment(self._axis._slot(x), count)

    def _increment(mut self, slot: Int, count: UInt64) raises:
        _add_count(self._counts, slot, count)

    def fill_many[width: Int = 1](mut self, values: ImmSpan[Float64, _]) raises:
        """Count a borrowed batch in order in O(n+1). Empty input does nothing.

        Width is a power of two, with scalar width 1 and O(width) scratch.
        On count overflow, keep exactly the successful prefix.
        """
        comptime assert width > 0 and (width & (width - 1)) == 0
        var i = 0
        comptime if width > 1:
            while i <= len(values) - width:
                # SAFETY: Complete in-bounds block, only scalar alignment.
                var block = values.unsafe_ptr().unsafe_load[
                    width=width, alignment=8
                ](i)
                var slots = self._axis._slots(block)
                # Lanes may alias. Commit in order even when a count overflows.
                comptime for lane in range(width):
                    self._increment(Int(slots[lane]), 1)
                i += width
        for j in range(i, len(values)):
            self.fill(values[j])

    def reset(mut self):
        """Zero all counts, including flows, in place in O(B)."""
        for ref count in self._counts:
            count = 0

    def merge(mut self, other: Self) raises:
        """Add all counts in O(B) with O(1) scratch. Borrow other.

        Incompatible axes or any count overflow raise before any change.
        """
        if (
            len(self) != len(other)
            or self._axis._low != other._axis._low
            or self._axis._high != other._axis._high
        ):
            raise Error("incompatible histogram axes")
        for i in range(len(self._counts)):
            if other._counts[i] > UInt64.max - self._counts[i]:
                raise Error("histogram count overflow")
        for i in range(len(self._counts)):
            self._counts[i] += other._counts[i]

    def counts_for_scan(self) raises -> List[Int]:
        """Own regular counts in O(B) time and space for an IntSum scan from 0.

        Raise if their sum exceeds Int.max. Flow counts are excluded.
        """
        var result = List[Int](capacity=len(self))
        var remaining = UInt64(Int.max)
        for i in range(len(self)):
            var count = self._counts[i]
            if count > remaining:
                raise Error("histogram offsets exceed Int.max")
            remaining -= count
            result.append(Int(count))
        return result^


def _add_count(mut counts: List[UInt64], slot: Int, count: UInt64) raises:
    if count > UInt64.max - counts[slot]:
        raise Error("histogram count overflow")
    counts[slot] += count
