"""Dense interval algebra. See docs/continuous-intervals.md."""


enum IntervalBounds(Equatable, ImplicitlyCopyable, Writable):
    """Inclusion tests for the lower and upper coordinates, respectively."""

    case open
    case right_open
    case left_open
    case closed

    def includes_lower(self) -> Bool:
        """Return whether the lower test permits equality in O(1)."""
        return self == Self.closed or self == Self.right_open

    def includes_upper(self) -> Bool:
        """Return whether the upper test permits equality in O(1)."""
        return self == Self.closed or self == Self.left_open


struct ContinuousInterval[T: Comparable & Movable & Deinitable](
    Boolable, Copyable where conforms_to(T, Copyable), Equatable, Movable
):
    """Owned coordinates in a dense total order, excluding NaNs.

    A reversed pair is empty. The gap between distinct ordered
    coordinates is nonempty even for integer representations.
    O(1) space and O(1) per operation plus coordinate costs.
    Copying, when supported, copies both endpoints.
    """

    var _low: Self.T
    var _high: Self.T
    var _bounds: IntervalBounds

    def __init__(
        out self,
        var low: Self.T,
        var high: Self.T,
        bounds: IntervalBounds = IntervalBounds.right_open,
    ):
        """Consume both endpoints, preserving order and policy even if empty."""
        self._low = low^
        self._high = high^
        self._bounds = bounds

    def lower(self) -> ref[self._low] Self.T:
        """Borrow the original first coordinate until move or drop."""
        return self._low

    def upper(self) -> ref[self._high] Self.T:
        """Borrow the original second coordinate until move or drop."""
        return self._high

    def bounds(self) -> IntervalBounds:
        """Return the two inclusion decisions."""
        return self._bounds

    def is_empty(self) -> Bool:
        """Return true for reversed bounds or excluded coincident ends."""
        if self._bounds == IntervalBounds.closed:
            return self._high < self._low
        return not self._low < self._high

    def is_singleton(self) -> Bool:
        """Return true for equal endpoints with both included."""
        return self._bounds == IntervalBounds.closed and self._low == self._high

    def __bool__(self) -> Bool:
        """Return true for nonempty intervals."""
        return not self.is_empty()

    def __eq__(self, other: Self) -> Bool:
        """Compare represented sets, including equality of all empty sets."""
        if self.is_empty():
            return other.is_empty()
        return (
            self._bounds == other._bounds
            and self._low == other._low
            and self._high == other._high
        )
