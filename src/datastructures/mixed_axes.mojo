"""Typed product of independent histogram axes. See docs/mixed-histogram.md."""

from std.collections import Array
from std.sys import size_of
from .binning_axis import BinningAxis
from .category_histogram import _copy_labels, _label_index
from .histogram_nd import HistogramError
from .variable_histogram import _edge_index, _validated_edges


struct VariableAxis(BinningAxis, Equatable):
    """Own B+1 finite, strictly increasing edges. Copy in O(B) time and space.
    """

    comptime Coordinate = Float64
    comptime ordered = True

    var _edges: List[Float64]

    def __init__(out self, edges: List[Float64]) raises HistogramError:
        """Check and copy at least two edges in O(B) time and space."""
        try:
            self._edges = _validated_edges(edges, size_of[Float64]())
        except:
            raise HistogramError.invalid_axis

    def __eq__(self, other: Self) -> Bool:
        """Compare every ordered edge exactly in O(B) time."""
        return self._edges == other._edges

    def __len__(self) -> Int:
        """Number of regular bins in O(1)."""
        return len(self._edges) - 1

    def index(self, x: Float64) -> Int:
        """Find [edge i, edge i+1) in O(log B). NaN maps to overflow."""
        return _edge_index(self._edges, x)

    def edge(self, i: Int) raises HistogramError -> Float64:
        """Read a boundary in O(1). Require 0 <= i <= B."""
        if i < 0 or i > len(self):
            raise HistogramError.invalid_index
        return self._edges[i]


struct CategoryAxis[K: Copyable & Deinitable & Equatable](
    BinningAxis, Equatable
):
    """Own distinct labels in insertion order. No underflow bin."""

    comptime Coordinate = Self.K
    comptime ordered = False

    var _labels: List[Self.K]

    def __init__(out self, labels: List[Self.K]) raises HistogramError:
        """Copy B labels after O(B²) equality checks. Empty is valid."""
        try:
            self._labels = _copy_labels(labels)
        except:
            raise HistogramError.invalid_axis

    def __eq__(self, other: Self) -> Bool:
        """Compare labels in order using at most B equality tests."""
        return self._labels == other._labels

    def __len__(self) -> Int:
        """Number of known labels in O(1)."""
        return len(self._labels)

    def index(self, x: Self.K) -> Int:
        """Return the matching index or B in at most B comparisons."""
        return _label_index(self._labels, x)

    def label(self, i: Int) raises HistogramError -> Self.K:
        """Copy a label in one element copy. Require 0 <= i < B."""
        if i < 0 or i >= len(self):
            raise HistogramError.invalid_index
        return self._labels[i].copy()


struct MixedAxes[*Axes: BinningAxis](Copyable, Movable):
    """Own a nonempty tuple of independently typed bin classifiers."""

    comptime rank = Self.Axes.length
    comptime _Input[A: BinningAxis]: Copyable & Deinitable = A.Coordinate
    comptime Point = Tuple[*Self.Axes.Map[Self._Input]()]
    comptime Indices = Array[Int, Self.rank]
    var _axes: Tuple[*Self.Axes]
    var _first: Self.Indices
    var _stop: Self.Indices
    var _group: Self.Indices
    var _sizes: Self.Indices
    var _windowed: Bool

    def __init__(out self, var axes: Tuple[*Self.Axes]):
        """Take the tuple and snapshot lengths in one query per axis."""
        comptime assert Self.rank > 0, "mixed axes require positive rank"
        self._first = Self.Indices(fill=0)
        self._sizes = Self.Indices(fill=0)
        comptime for d in range(Self.rank):
            self._sizes[d] = len(axes[d])
        self._stop = self._sizes.copy()
        self._group = Self.Indices(fill=1)
        self._windowed = False
        self._axes = axes^

    def source_axis[d: Int](self) -> Self.Axes[d]:
        """Copy the classifier at a valid zero-based dimension."""
        return self._axes[d].copy()

    def bins(self) -> Self.Indices:
        """Copy regular bin counts in O(rank)."""
        return self._sizes.copy()

    @inline(.always)
    def indices(self, point: Self.Point) -> Self.Indices:
        """Classify once per axis and shift to the current bin windows."""
        var b = Self.Indices(fill=0)
        comptime for d in range(Self.rank):
            b[d] = self._axes[d].index(
                rebind[Self.Axes[d].Coordinate](point[d])
            )
        if not self._windowed:
            return b^
        comptime for d in range(Self.rank):
            var i = b[d]
            if i < self._first[d]:
                b[d] = -1 if Self.Axes[d].ordered else self._sizes[d]
            elif i >= self._stop[d]:
                b[d] = self._sizes[d]
            else:
                i -= self._first[d]
                b[d] = i if self._group[d] == 1 else i // self._group[d]
        return b^
