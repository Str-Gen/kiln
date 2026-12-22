"""Mergeable sample profiles. See docs/blue1/profile_histogram.md."""

from std.math import fma, isfinite
from std.sys import size_of
from .variable_histogram import _edge_index, _validated_edges
from .weighted_histogram import _Sum


struct ProfileBin(ImplicitlyCopyable):
    """Snapshot of one population. All reads and copies take O(1)."""

    var _count: Int
    var _mean: _Sum
    var _m2: _Sum

    def __init__(out self):
        """Start empty, with no defined mean or variance."""
        self._count = 0
        self._mean = _Sum(0, 0)
        self._m2 = _Sum(0, 0)

    def count(self) -> Int:
        """Return the sample count."""
        return self._count

    def mean(self) -> Optional[Float64]:
        """Arithmetic mean or None when empty."""
        if not self._count:
            return None
        return self._mean.main + self._mean.correction

    def population_variance(self) -> Optional[Float64]:
        """Mean squared deviation or None when empty."""
        if not self._count:
            return None
        return (self._m2.main + self._m2.correction) / Float64(self._count)

    def sample_variance(self) -> Optional[Float64]:
        """Squared deviations divided by n-1, or None below two samples."""
        if self._count < 2:
            return None
        return (self._m2.main + self._m2.correction) / Float64(self._count - 1)

    def _merged(self, other: Self) raises -> Self:
        if not self._count:
            return other
        if not other._count:
            return self
        var n = self._count + other._count
        if n > 1 << 53:
            raise Error("profile count exceeds exact integer range")
        var a = Float64(self._count)
        var b = Float64(other._count)
        var total = Float64(n)
        var diff = other._mean.merged(
            _Sum(-self._mean.main, -self._mean.correction)
        )
        var delta = diff.main + diff.correction
        # The between-group correction is delta² * a*b/(a+b).
        # Scale one factor first so a finite singleton pair can have
        # a representable M2 even if squaring delta alone overflows.
        var cross = delta * (delta * (a * (b / total)))
        if not isfinite(cross):
            raise Error("profile squared deviation overflow")
        var result = Self()
        result._count = n
        result._m2 = self._m2.merged(other._m2).plus(cross)
        # Accumulate the weighted difference as two terms. Recover
        # product and quotient residuals before cancellation at the mean.
        var product = diff.main * b
        var residual = fma(diff.main, b, -product) + diff.correction * b
        var q = product / total
        var low = (fma(-q, total, product) + residual) / total
        result._mean = self._mean.plus(q).plus(low)
        return result


struct ProfileHistogram(Copyable, Movable, Sized):
    """Own B regular sample populations and two flow populations.

    O(B) storage and independent copy. No borrowed result or partial edit.
    """

    var _edges: List[Float64]
    var _bins: List[ProfileBin]

    def __init__(out self, edges: List[Float64]) raises:
        """Copy finite increasing edges, checking layout and B>=1 in O(B)."""
        self._edges = _validated_edges(edges, size_of[ProfileBin]())
        self._bins = List[ProfileBin](length=len(edges) + 1, fill=ProfileBin())

    def __len__(self) -> Int:
        """Number of regular bins, O(1)."""
        return len(self._edges) - 1

    def index(self, x: Float64) raises -> Int:
        """Classify finite x in O(log(B+1)). Flow indices are -1 and B."""
        if not isfinite(x):
            raise Error("nonfinite coordinate")
        return _edge_index(self._edges, x)

    def fill(mut self, x: Float64, sample: Float64) raises:
        """Add one finite sample in O(log(B+1)). Reject numeric overflow."""
        var i = self.index(x) + 1
        if not isfinite(sample):
            raise Error("nonfinite sample")
        var item = ProfileBin()
        item._count = 1
        item._mean = _Sum(sample, 0)
        self._bins[i] = self._bins[i]._merged(item)

    def __getitem__(self, i: Int) raises -> ProfileBin:
        """Read a regular profile in O(1), raising outside [0,B)."""
        if i < 0 or i >= len(self):
            raise Error("profile index out of bounds")
        return self._bins[i + 1]

    def underflow(self) -> ProfileBin:
        """Read the profile below the first edge, O(1)."""
        return self._bins[0]

    def overflow(self) -> ProfileBin:
        """Read the profile at or above the last edge, O(1)."""
        return self._bins[len(self) + 1]

    def merge(mut self, other: Self) raises:
        """Combine compatible bins in O(B) time and space. Borrow other.

        Incompatible edges or numeric overflow raise before any change.
        """
        if self._edges != other._edges:
            raise Error("incompatible profile histogram edges")
        var result = List[ProfileBin](capacity=len(self._bins))
        for i in range(len(self._bins)):
            result.append(self._bins[i]._merged(other._bins[i]))
        self._bins = result^
