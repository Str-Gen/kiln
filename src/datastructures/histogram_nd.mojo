"""Fixed-rank histograms with regular axes and independent flow policies."""

from std.collections import Array
from std.math import isfinite, min, max

from .binning_axis import BinningAxis
from .histogram import RegularAxis
from .multi_array import MultiArray
from .weighted_histogram import WeightTotals, _Sum, _Weights


enum HistogramError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid axis, shape, index, aggregation or transform."""

    case invalid_axis
    case invalid_shape
    case storage_bounds
    case invalid_index
    case length_mismatch
    case count_overflow
    case invalid_weight
    case weight_overflow
    case invalid_projection
    case invalid_window


trait HistogramAccumulator:
    """Pure value updates in input order. Empty must be a merge identity.

    Cells, input amounts and output snapshots have independent value
    semantics. Grouping an inexact accumulator can change rounding.
    """

    comptime Input: ImplicitlyCopyable & Deinitable
    comptime Cell: ImplicitlyCopyable & Deinitable
    comptime Output: ImplicitlyCopyable & Deinitable

    @staticmethod
    def empty() -> Self.Cell:
        """Create an independent empty cell."""
        ...

    @staticmethod
    def unit() -> Self.Input:
        """Return the default amount for a single observation."""
        ...

    @staticmethod
    def add(a: Self.Cell, b: Self.Input) raises HistogramError -> Self.Cell:
        """Return a completed update or reject it without mutation."""
        ...

    @staticmethod
    def merge(a: Self.Cell, b: Self.Cell) raises HistogramError -> Self.Cell:
        """Append b's summary to a or reject the combination."""
        ...

    @staticmethod
    def result(a: Self.Cell) -> Self.Output:
        """Read a snapshot without changing future updates."""
        ...


struct CountBins(HistogramAccumulator):
    """Checked UInt64 counts. All operations take constant time."""

    comptime Input = UInt64
    comptime Cell = UInt64
    comptime Output = UInt64

    @staticmethod
    def empty() -> UInt64:
        return 0

    @staticmethod
    def unit() -> UInt64:
        return 1

    @staticmethod
    def add(a: UInt64, b: UInt64) raises HistogramError -> UInt64:
        if b > UInt64.max - a:
            raise HistogramError.count_overflow
        return a + b

    @staticmethod
    def merge(a: UInt64, b: UInt64) raises HistogramError -> UInt64:
        return Self.add(a, b)

    @staticmethod
    def result(a: UInt64) -> UInt64:
        return a


struct WeightedBins(HistogramAccumulator):
    """Compensated sums of finite signed weights and squares in O(1)."""

    comptime Input = Float64
    comptime Cell = _Weights
    comptime Output = WeightTotals

    @staticmethod
    def empty() -> _Weights:
        return _Weights(_Sum(0, 0), _Sum(0, 0))

    @staticmethod
    def unit() -> Float64:
        return 1

    @staticmethod
    def add(a: _Weights, b: Float64) raises HistogramError -> _Weights:
        if not isfinite(b):
            raise HistogramError.invalid_weight
        try:
            return _Weights(a.weights.plus(b), a.squares.plus(b * b))
        except:
            raise HistogramError.weight_overflow

    @staticmethod
    def merge(a: _Weights, b: _Weights) raises HistogramError -> _Weights:
        try:
            return _Weights(
                a.weights.merged(b.weights), a.squares.merged(b.squares)
            )
        except:
            raise HistogramError.weight_overflow

    @staticmethod
    def result(a: _Weights) -> WeightTotals:
        return a.totals()


struct HistogramAxis(BinningAxis, Equatable, ImplicitlyCopyable):
    """Regular [low, high) bins with optional flow storage. O(1) per call.

    Keep the original classifier after grouping to preserve its decisions
    even when floating-point edges are not exactly representable.
    """

    comptime Coordinate = Float64
    comptime ordered = True

    var _base: RegularAxis
    var _first: Int
    var _factor: Int
    var _bins: Int
    var _underflow: Bool
    var _overflow: Bool

    def __init__(
        out self,
        bins: Int,
        low: Float64,
        high: Float64,
        *,
        underflow: Bool = True,
        overflow: Bool = True,
    ) raises HistogramError:
        """Check size, finite bounds and resolution as for RegularAxis."""
        try:
            self._base = RegularAxis(bins, low, high)
        except:
            raise HistogramError.invalid_axis
        self._first = 0
        self._factor = 1
        self._bins = bins
        self._underflow = underflow
        self._overflow = overflow

    def __eq__(self, other: Self) -> Bool:
        """Compare original bounds, grouping and flow defaults in O(1)."""
        return (
            self._base._low == other._base._low
            and self._base._high == other._base._high
            and self._base._bins == other._base._bins
            and self._first == other._first
            and self._factor == other._factor
            and self._bins == other._bins
            and self._underflow == other._underflow
            and self._overflow == other._overflow
        )

    def __len__(self) -> Int:
        """Return the number of regular bins."""
        return self._bins

    def has_underflow(self) -> Bool:
        """Return whether values below the first bin are stored."""
        return self._underflow

    def has_overflow(self) -> Bool:
        """Return whether values beyond the last bin and NaNs are stored."""
        return self._overflow

    def extent(self) -> Int:
        """Count all stored bins, including enabled flows."""
        return self._bins + Int(self._underflow) + Int(self._overflow)

    def index(self, x: Float64) -> Int:
        """Return -1 below, len(self) above or for NaN, even for disabled flows.
        """
        var slot = self._base._slot(x)
        if slot == len(self._base) or slot < self._first:
            return -1
        if slot > len(self._base):
            return self._bins
        return min((slot - self._first) // self._factor, self._bins)

    @inline(.always)
    def _indices[w: Int, //](self, x: SIMD[.float64, w]) -> SIMD[.int, w]:
        var slots = self._base._slots(x).cast[.int]()
        var below = slots.eq(len(self._base)) | slots.lt(self._first)
        var v = slots
        if self._factor != 1 or self._first != 0:
            v = max(slots - self._first, 0) // self._factor
        return below.select(-1, min(v, self._bins))

    def _contains(self, index: Int) -> Bool:
        return -Int(self._underflow) <= index and index < self._bins + Int(
            self._overflow
        )


struct Histogram[rank: Int, P: HistogramAccumulator = CountBins](
    Copyable, Movable, Sized
):
    """Own a dense histogram of positive rank. Cells are row-major.

    Each axis has its own pair of flow switches. Copying all s cells and
    r axes costs O(s+r). Point operations use O(r) work with the built-in
    policies. No operation returns a reference into the histogram.
    """

    var _axes: Array[HistogramAxis, Self.rank]
    var _cells: MultiArray[Self.P.Cell, Self.rank]

    def __init__(
        out self, axes: Array[HistogramAxis, Self.rank]
    ) raises HistogramError:
        """Copy axes and initialize empty cells after checking storage size."""
        comptime assert Self.rank > 0, "histogram rank must be positive"
        self._axes = axes.copy()
        var dims = Array[Int, Self.rank](fill=0)
        for d in range(Self.rank):
            dims[d] = axes[d].extent()
        try:
            self._cells = MultiArray[Self.P.Cell, Self.rank](
                dims, fill=Self.P.empty()
            )
        except:
            raise HistogramError.storage_bounds

    def __len__(self) -> Int:
        """Count all physical cells, including enabled flows, in O(1)."""
        return len(self._cells)

    def shape(self) -> Array[Int, Self.rank]:
        """Copy the physical extents in axis order."""
        return self._cells._layout.shape.copy()

    def axis(self, d: Int) raises HistogramError -> HistogramAxis:
        """Copy one zero-based axis in O(1) or reject an invalid index."""
        if d < 0 or d >= Self.rank:
            raise HistogramError.invalid_axis
        return self._axes[d]

    def indices(
        self, point: Array[Float64, Self.rank]
    ) -> Array[Int, Self.rank]:
        """Classify every coordinate, including disabled flows."""
        var bins = Array[Int, Self.rank](fill=0)
        for d in range(Self.rank):
            bins[d] = self._axes[d].index(point[d])
        return bins^

    def _slot(self, bins: Array[Int, Self.rank]) -> Int:
        var slot = 0
        for d in range(Self.rank):
            var axis = self._axes[d]
            if not axis._contains(bins[d]):
                return -1
            slot += self._cells._layout.step[d] * (
                bins[d] + Int(axis._underflow)
            )
        return slot

    def at(
        self, bins: Array[Int, Self.rank]
    ) raises HistogramError -> Self.P.Output:
        """Snapshot a cell. Reject disabled flows or out-of-range indices."""
        var slot = self._slot(bins)
        if slot < 0:
            raise HistogramError.invalid_index
        return Self.P.result(self._cells._data[slot])

    def _add(mut self, slot: Int, amount: Self.P.Input) raises HistogramError:
        self._cells._data[slot] = Self.P.add(self._cells._data[slot], amount)

    def fill(
        mut self, point: Array[Float64, Self.rank], amount: Self.P.Input
    ) raises HistogramError -> Bool:
        """Store an observation or return False for any disabled flow.

        Dropped observations ignore amount. A failed update changes no cell.
        """
        var slot = self._slot(self.indices(point))
        if slot < 0:
            return False
        self._add(slot, amount)
        return True

    def fill(
        mut self, point: Array[Float64, Self.rank]
    ) raises HistogramError -> Bool:
        """Add one default observation under the same checks as fill."""
        return self.fill(point, Self.P.unit())
