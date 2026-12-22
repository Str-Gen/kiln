"""Compensated per-bin weights. See docs/blue1/weighted_histogram.md."""

from std.math import isfinite
from std.sys import size_of
from .variable_histogram import _edge_index, _validated_edges


@fieldwise_init
struct WeightTotals(ImplicitlyCopyable):
    """Owned snapshot of the sum of weights and sum of squared weights."""

    var sum_weights: Float64
    var sum_squares: Float64


@fieldwise_init
struct _Sum(ImplicitlyCopyable):
    var main: Float64
    var correction: Float64

    def plus(self, x: Float64) raises -> Self:
        # Add the rounding residual with the larger term first. The order
        # of these subtractions matters for near-cancelling signed weights.
        var total = self.main + x
        var residual: Float64
        if abs(self.main) >= abs(x):
            residual = (self.main - total) + x
        else:
            residual = (x - total) + self.main
        var error = self.correction + residual
        if (
            not isfinite(total)
            or not isfinite(error)
            or not isfinite(total + error)
        ):
            raise Error("weight accumulator overflow")
        return Self(total, error)

    def merged(self, other: Self) raises -> Self:
        return self.plus(other.main).plus(other.correction)


@fieldwise_init
struct _Weights(ImplicitlyCopyable):
    var weights: _Sum
    var squares: _Sum

    def totals(self) -> WeightTotals:
        return WeightTotals(
            self.weights.main + self.weights.correction,
            self.squares.main + self.squares.correction,
        )


struct WeightedHistogram(Copyable, Movable, Sized):
    """Own B regular bins, two flows and a private copy of B+1 edges.

    O(B) storage and independent copy. Readouts are values. All reported
    errors leave the histogram unchanged.
    """

    var _edges: List[Float64]
    var _bins: List[_Weights]

    def __init__(out self, edges: List[Float64]) raises:
        """Check storage and copy at least two finite increasing edges in O(B).
        """
        self._edges = _validated_edges(edges, size_of[_Weights]())
        self._bins = List[_Weights](
            length=len(edges) + 1, fill=_Weights(_Sum(0, 0), _Sum(0, 0))
        )

    def __len__(self) -> Int:
        """Regular bin count, excluding flows, O(1)."""
        return len(self._edges) - 1

    def index(self, x: Float64) raises -> Int:
        """Classify finite x in O(log(B+1)). Flow indices are -1 and B."""
        if not isfinite(x):
            raise Error("nonfinite coordinate")
        return _edge_index(self._edges, x)

    def fill(mut self, x: Float64, weight: Float64 = 1) raises:
        """Add a finite signed weight and its finite square in O(log(B+1))."""
        var slot = self.index(x) + 1
        if not isfinite(weight):
            raise Error("nonfinite weight")
        var square = weight * weight
        if not isfinite(square):
            raise Error("squared weight overflow")
        var previous = self._bins[slot]
        var total = previous.weights.plus(weight)
        var squares = previous.squares.plus(square)
        self._bins[slot] = _Weights(total, squares)

    def __getitem__(self, i: Int) raises -> WeightTotals:
        """Snapshot regular bin i in O(1). Raise outside [0,B)."""
        if i < 0 or i >= len(self):
            raise Error("weighted bin index out of bounds")
        return self._bins[i + 1].totals()

    def underflow(self) -> WeightTotals:
        """Snapshot weights below the first edge, O(1)."""
        return self._bins[0].totals()

    def overflow(self) -> WeightTotals:
        """Snapshot weights at or above the last edge, O(1)."""
        return self._bins[len(self) + 1].totals()

    def merge(mut self, other: Self) raises:
        """Add all bins from a borrowed compatible histogram in O(B) time and space.
        """
        if self._edges != other._edges:
            raise Error("incompatible weighted histogram edges")
        var next = List[_Weights](capacity=len(self._bins))
        for i in range(len(self._bins)):
            var a = self._bins[i]
            var b = other._bins[i]
            next.append(
                _Weights(
                    a.weights.merged(b.weights), a.squares.merged(b.squares)
                )
            )
        self._bins = next^
