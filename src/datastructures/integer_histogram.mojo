"""Direct-address integer bins. See docs/blue1/integer_histogram.md."""

from std.sys import size_of
from .binning_axis import BinningAxis
from .histogram import _add_count


struct IntegerAxis(BinningAxis, Equatable, ImplicitlyCopyable):
    """Fixed half-open Int domain with distinct underflow and overflow.

    All operations and copies take O(1) time and storage.
    """

    comptime Coordinate = Int
    comptime ordered = True

    var _low: Int
    var _high: Int

    def __init__(out self, low: Int, high: Int) raises:
        """Reject empty, descending or unrepresentable lengths including flows.
        """
        # With a negative low, low + (Int.max - 2) is representable.
        # With a nonnegative low, subtracting after the order test is safe.
        if low >= high:
            raise Error("integer axis must be increasing")
        if low < 0:
            if high > low + (Int.max - 2):
                raise Error("integer axis too long")
        elif high - low > Int.max - 2:
            raise Error("integer axis too long")
        self._low = low
        self._high = high

    def __eq__(self, other: Self) -> Bool:
        """Compare the two endpoints in O(1)."""
        return self._low == other._low and self._high == other._high

    def __len__(self) -> Int:
        """Return the number of regular bins."""
        return self._high - self._low

    def low(self) -> Int:
        """Return the first included integer."""
        return self._low

    def high(self) -> Int:
        """Return the exclusive upper endpoint."""
        return self._high

    def index(self, x: Int) -> Int:
        """Return -1 below low, len(self) at or above high, else x-low."""
        if x < self._low:
            return -1
        if x >= self._high:
            return len(self)
        return x - self._low


struct IntegerHistogram(Copyable, Movable, Sized):
    """Own B regular counts and two flows. Independent O(B) copies.

    Read and fill operations are O(1). No borrowed storage escapes.
    """

    var _axis: IntegerAxis
    var _counts: List[UInt64]

    def __init__(out self, low: Int, high: Int) raises:
        """Build zero counts in O(B). Check axis and slot bytes first."""
        self._axis = IntegerAxis(low, high)
        if len(self._axis) + 2 > Int.max // size_of[UInt64]():
            raise Error("integer histogram allocation too large")
        self._counts = List[UInt64](length=len(self._axis) + 2, fill=0)

    def __len__(self) -> Int:
        """Number of regular bins, excluding both flows."""
        return len(self._axis)

    def index(self, x: Int) -> Int:
        """Use IntegerAxis.index including -1 and len(self) for flows."""
        return self._axis.index(x)

    def fill(mut self, x: Int, count: UInt64 = 1) raises:
        """Add count to the selected bin, raising on overflow unchanged."""
        _add_count(self._counts, self._axis.index(x) + 1, count)

    def __getitem__(self, i: Int) raises -> UInt64:
        """Return the regular count at i, raising outside [0,len(self))."""
        if i < 0 or i >= len(self):
            raise Error("integer bin index out of bounds")
        return self._counts[i + 1]

    def underflow(self) -> UInt64:
        """Read the count below the inclusive lower endpoint."""
        return self._counts[0]

    def overflow(self) -> UInt64:
        """Read the count at or above the exclusive upper endpoint."""
        return self._counts[len(self) + 1]
