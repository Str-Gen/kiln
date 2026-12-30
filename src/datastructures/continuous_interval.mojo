"""Dense interval algebra. See docs/continuous-intervals.md."""
from std.bit import pop_count
from std.collections import ImmSpan
from ._lane_mask import _lane_mask
from .stable_partition import LanePredicate
from .static_vector import StaticVector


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

    def contains(self, point: Self.T) -> Bool:
        """Test the point against both boundaries without copying it."""
        var after = (
            point
            >= self._low if self._bounds.includes_lower() else point
            > self._low
        )
        var before = (
            point
            <= self._high if self._bounds.includes_upper() else point
            < self._high
        )
        return after and before

    def _starts_no_later(self, other: Self) -> Bool:
        return self._low < other._low or (
            self._low == other._low
            and (
                self._bounds.includes_lower()
                or not other._bounds.includes_lower()
            )
        )

    def _ends_no_earlier(self, other: Self) -> Bool:
        return self._high > other._high or (
            self._high == other._high
            and (
                self._bounds.includes_upper()
                or not other._bounds.includes_upper()
            )
        )

    def covers(self, other: Self) -> Bool:
        """Test set inclusion by borrow. Every interval covers the empty set."""
        return other.is_empty() or (
            self._starts_no_later(other) and self._ends_no_earlier(other)
        )

    def __contains__(self, point: Self.T) -> Bool:
        """Equivalent to contains(point)."""
        return self.contains(point)

    def __contains__(self, other: Self) -> Bool:
        """Equivalent to covers(other)."""
        return self.covers(other)

    def _before(self, other: Self) -> Bool:
        return self._high < other._low or (
            self._high == other._low
            and not (
                self._bounds.includes_upper() and other._bounds.includes_lower()
            )
        )

    def overlaps(self, other: Self) -> Bool:
        """Test for a shared point by borrow. Empty intervals never overlap."""
        return not (
            self.is_empty()
            or other.is_empty()
            or self._before(other)
            or other._before(self)
        )

    @staticmethod
    def _from_ends(
        low: Self.T, left: Bool, high: Self.T, right: Bool
    ) -> Self where conforms_to(Self.T, Copyable):
        var bounds: IntervalBounds
        if left:
            bounds = (
                IntervalBounds.closed if right else IntervalBounds.right_open
            )
        else:
            bounds = IntervalBounds.left_open if right else IntervalBounds.open
        return Self(low.copy(), high.copy(), bounds)

    @staticmethod
    def _meet(
        low: Self, high: Self
    ) -> Self where conforms_to(Self.T, Copyable):
        return Self._from_ends(
            low._low,
            low._bounds.includes_lower(),
            high._high,
            high._bounds.includes_upper(),
        )

    def intersection(
        self, other: Self
    ) -> Self where conforms_to(Self.T, Copyable):
        """Copy the later lower and earlier upper bound, even if disjoint.

        Equal coordinates on a side require both inclusions. Return an
        independent interval, possibly empty. Neither input changes.
        """
        # At coincident endpoints an open boundary is more restrictive.
        var use_own_high = other._ends_no_earlier(self)
        if other._starts_no_later(self):
            if use_own_high:
                return Self._meet(self, self)
            return Self._meet(self, other)
        if use_own_high:
            return Self._meet(other, self)
        return Self._meet(other, other)

    def difference(
        self, other: Self
    ) -> StaticVector[Self, 2] where conforms_to(Self.T, Copyable):
        """Copy the zero to two ordered pieces of self outside other.

        No container allocation. Empty self gives no pieces. An empty
        or disjoint cut leaves a nonempty self intact. No borrow escapes.
        """
        var out = StaticVector[Self, 2]()
        if self.is_empty():
            return out^
        if not self.overlaps(other):
            _ = out.try_append(self.copy())
            return out^
        # Each strict extension beyond the overlap leaves one piece.
        # Flip inclusion at the shared cut to keep exactly one copy
        # of every boundary point across the overlap and its complement.
        if not other._starts_no_later(self):
            _ = out.try_append(
                Self._from_ends(
                    self._low,
                    self._bounds.includes_lower(),
                    other._low,
                    not other._bounds.includes_lower(),
                )
            )
        if not other._ends_no_earlier(self):
            _ = out.try_append(
                Self._from_ends(
                    other._high,
                    not other._bounds.includes_upper(),
                    self._high,
                    self._bounds.includes_upper(),
                )
            )
        return out^


struct IntervalPredicate[d: DType](Copyable, LanePredicate, Movable):
    """O(1) numeric snapshot for membership, counting and stable selection."""

    comptime dtype = Self.d
    var _low: Scalar[Self.d]
    var _high: Scalar[Self.d]
    var _left: Bool
    var _right: Bool

    def __init__(out self, window: ContinuousInterval[Scalar[Self.d]]):
        """Copy the coordinates and inclusion decisions. Exclude NaN endpoints.
        """
        self._low = window.lower()
        self._high = window.upper()
        self._left = window.bounds().includes_lower()
        self._right = window.bounds().includes_upper()

    @inline(.always)
    def matches[width: Int](self, x: SIMD[Self.d, width]) -> SIMD[.bool, width]:
        """Classify independent lanes in O(width) work. NaN points miss."""
        var lower = x.ge(self._low) if self._left else x.gt(self._low)
        var upper = x.le(self._high) if self._right else x.lt(self._high)
        return lower & upper

    def count[width: Int = 1](self, points: ImmSpan[Scalar[Self.d], _]) -> Int:
        """Count matches in a borrowed span, zero for empty input.

        Width is a power of two in 1..64. O(1+n) work, O(width)
        scratch, no extra alignment or padding. Nothing is retained.
        """
        comptime assert width in (
            1,
            2,
            4,
            8,
            16,
            32,
            64,
        ), "invalid interval width"
        var total = 0
        var i = 0
        comptime if width > 1:
            while len(points) - i >= width:
                # SAFETY: all lanes are in the span at scalar alignment.
                var group = points.unsafe_ptr().unsafe_load[width=width](i)
                total += Int(pop_count(_lane_mask(self.matches[width](group))))
                i += width
        while i < len(points):
            total += Int(self.matches[1](points[i]))
            i += 1
        return total
