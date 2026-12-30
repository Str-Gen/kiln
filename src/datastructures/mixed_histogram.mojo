"""Dense mixed-axis histograms. See docs/mixed-histogram.md."""

from std.collections import Array
from .binning_axis import BinningAxis
from .histogram_nd import HistogramError, HistogramAccumulator, CountBins
from .mixed_axes import MixedAxes
from .multi_array import MultiArray


@fieldwise_init
struct FlowBins(ImplicitlyCopyable):
    """Select optional physical slots for one dimension in O(1)."""

    var underflow: Bool
    var overflow: Bool


struct MixedHistogram[*Axes: BinningAxis, P: HistogramAccumulator = CountBins](
    Copyable, Movable, Sized
):
    """Own classifiers and a dense row-major table of accumulator cells.

    Copy all axes and s cells independently. For rank r allow O(r+s)
    plus classifier copy costs. Never retain point or index arguments.
    """

    comptime Schema = MixedAxes[*Self.Axes]
    comptime rank = Self.Axes.length
    comptime Point = Self.Schema.Point
    comptime Indices = Self.Schema.Indices
    comptime Flows = Array[FlowBins, Self.rank]
    comptime _Storage = MultiArray[Self.P.Cell, Self.rank]

    var _schema: Self.Schema
    var _flows: Self.Flows
    var _cells: Self._Storage

    def __init__(out self, var axes: Self.Schema) raises HistogramError:
        """Consume the axes using their default flow preferences."""
        var flows = Self.Flows(fill=FlowBins(False, False))
        comptime for d in range(Self.rank):
            ref a = axes._axes[d]
            flows[d] = FlowBins(a.has_underflow(), a.has_overflow())
        self = Self(axes^, flows)

    def __init__(
        out self, var axes: Self.Schema, flows: Self.Flows
    ) raises HistogramError:
        """Consume axes, copy storage flags and initialize empty cells.

        Reject unordered underflow or unrepresentable extents and products.
        O(r+s) time and space beyond the axes for constant-cost cells.
        An empty dimension gives zero storage.
        """
        var dims = axes.bins()
        comptime for d in range(Self.rank):
            var flags = flows[d]
            if dims[d] < 0 or (flags.underflow and not Self.Axes[d].ordered):
                raise HistogramError.invalid_axis
            var extra = Int(flags.underflow) + Int(flags.overflow)
            if dims[d] > Int.max - extra:
                raise HistogramError.storage_bounds
            dims[d] += extra
        self._schema = axes^
        self._flows = flows.copy()
        try:
            self._cells = Self._Storage(dims, fill=Self.P.empty())
        except:
            raise HistogramError.storage_bounds

    def __len__(self) -> Int:
        """Return the number of stored cells, including flows, in O(1)."""
        return len(self._cells)

    def shape(self) -> Self.Indices:
        """Copy physical extents in O(rank)."""
        return self._cells._layout.shape.copy()

    def bins(self) -> Self.Indices:
        """Copy regular counts in O(rank)."""
        var dims = self.shape()
        for d in range(Self.rank):
            dims[d] -= Int(self._flows[d].underflow) + Int(
                self._flows[d].overflow
            )
        return dims^

    def flows(self, d: Int) raises HistogramError -> FlowBins:
        """Return a copy of the flags for a valid dimension in O(1)."""
        if d < 0 or d >= Self.rank:
            raise HistogramError.invalid_axis
        return self._flows[d]

    def indices(self, point: Self.Point) -> Self.Indices:
        """Classify in one lookup per coordinate, even for disabled flows."""
        return self._schema.indices(point)

    def _slot(self, bins: Self.Indices) -> Int:
        var slot = 0
        for d in range(Self.rank):
            var u = Int(self._flows[d].underflow)
            if bins[d] < -u or bins[d] >= self._cells._layout.shape[d] - u:
                return -1
            slot += (bins[d] + u) * self._cells._layout.step[d]
        return slot

    def at(self, bins: Self.Indices) raises HistogramError -> Self.P.Output:
        """Snapshot a stored logical index in O(rank) plus result cost.

        Reject out-of-range indices and disabled flows without mutation.
        """
        var slot = self._slot(bins)
        if slot < 0:
            raise HistogramError.invalid_index
        return Self.P.result(self._cells._data[slot])

    def fill(
        mut self, point: Self.Point, amount: Self.P.Input
    ) raises HistogramError -> Bool:
        """Classify once, then add to a single cell in O(rank) plus policy costs.

        Disabled flows return False before examining the amount. An
        accumulator failure leaves all cells unchanged.
        """
        var slot = self._slot(self.indices(point))
        if slot < 0:
            return False
        self._cells._data[slot] = Self.P.add(self._cells._data[slot], amount)
        return True

    def fill(mut self, point: Self.Point) raises HistogramError -> Bool:
        """Fill with the unit amount, under the same checks and bounds."""
        return self.fill(point, Self.P.unit())

    def total(self) raises HistogramError -> Self.P.Output:
        """Merge every stored cell in row-major order, starting at empty.

        O(s) merges and O(1) scratch. Propagate merge errors without mutation.
        """
        var a = Self.P.empty()
        for cell in self._cells._data:
            a = Self.P.merge(a, cell)
        return Self.P.result(a)
