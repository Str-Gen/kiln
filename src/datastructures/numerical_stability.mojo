"""Checked scalar numerical primitives. See docs/numerical-stability.md."""

from std.math import isfinite
from ._compensated import _Compensated


enum NumericError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid numeric argument or unrepresentable result."""

    case nonfinite
    case overflow


struct CompensatedSum(Copyable, Movable):
    """Ordered Float64 summation. Independent copies. O(1) time and storage per operation.
    """

    var _sum: Float64
    var _correction: Float64

    def __init__(out self):
        """Begin at zero with no pending error."""
        self._sum = 0
        self._correction = 0

    def reset(mut self):
        """Forget all terms."""
        self = Self()

    def value(self) -> Float64:
        """Return the rounded total, zero when empty. Keep the correction."""
        return self._sum + self._correction

    def add(mut self, x: Float64) raises NumericError:
        """Append one finite term. Reject overflow without modifying state."""
        if not isfinite(x):
            raise NumericError.nonfinite
        var next = _Compensated()
        next._sum = self._sum
        next._error = self._correction
        next.add(x)
        if not isfinite(next.value()):
            raise NumericError.overflow
        self._sum = next._sum
        self._correction = next._error

    def merge(mut self, other: Self) raises NumericError:
        """Append other's main term then correction. Reject overflow atomically.

        Preserve other. Rounding depends on partition and merge order.
        """
        var next = self.copy()
        next.add(other._sum)
        next.add(other._correction)
        self = next^
