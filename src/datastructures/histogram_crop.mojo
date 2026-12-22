"""Checked two-dimensional grouping. See docs/blue1/histogram_crop.md."""

from .dense_histogram_2d import DenseHistogram2D
from .sparse_histogram_2d import SparseHistogram2D
from .integer_histogram import IntegerAxis
from .histogram import _add_count


struct BinWindow(ImplicitlyCopyable, Sized):
    """Group regular bins in a nonempty interval. O(1) operations."""

    var _begin: Int
    var _end: Int
    var _factor: Int

    def __init__(out self, begin: Int, end: Int, factor: Int) raises:
        """Require 0 <= begin < end and a positive grouping factor."""
        if begin < 0 or begin >= end or factor <= 0:
            raise Error("invalid bin window")
        self._begin = begin
        self._end = end
        self._factor = factor

    def __len__(self) -> Int:
        """Number of regular groups, counting the last partial group."""
        var n = self._end - self._begin
        return n // self._factor + Int(n % self._factor != 0)

    def index(self, i: Int) -> Int:
        """Group for original logical bin i. Use -1 and len(self) outside."""
        if i < self._begin:
            return -1
        if i >= self._end:
            return len(self)
        return (i - self._begin) // self._factor

    def source_range(self, g: Int) raises -> Tuple[Int, Int]:
        """Original [begin,end) for regular group g. Invalid groups raise."""
        if g < 0 or g >= len(self):
            raise Error("group index outside window")
        var begin = self._begin + g * self._factor
        return (begin, begin + min(self._factor, self._end - begin))


enum ExcludedMass(Equatable, ImplicitlyCopyable, Writable):
    """Send excluded cells to the corresponding flow bins or discard once."""

    case to_flows
    case discard

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


@fieldwise_init
struct HistogramCrop(Copyable, Movable):
    """Owning dense groups and discarded mass. Independent O(output) copy."""

    var bins: DenseHistogram2D
    var discarded: UInt64

    def _add(
        mut self, i: Int, j: Int, value: UInt64, policy: ExcludedMass
    ) raises:
        if policy == ExcludedMass.discard and (
            i < 0
            or j < 0
            or i >= len(self.bins.row_axis())
            or j >= len(self.bins.column_axis())
        ):
            if value > UInt64.max - self.discarded:
                raise Error("discarded mass overflow")
            self.discarded += value
            return
        var slot = self.bins.slot(i, j)
        _add_count(self.bins._counts, slot, value)


def _empty_crop(
    r: IntegerAxis, c: IntegerAxis, rows: BinWindow, columns: BinWindow
) raises -> HistogramCrop:
    if rows._end > len(r) or columns._end > len(c):
        raise Error("window outside original axis")
    return HistogramCrop(
        DenseHistogram2D(
            IntegerAxis(0, len(rows)), IntegerAxis(0, len(columns))
        ),
        0,
    )


def crop_and_rebin(
    h: DenseHistogram2D,
    rows: BinWindow,
    columns: BinWindow,
    policy: ExcludedMass,
) raises -> HistogramCrop:
    """Group a borrowed dense table, including the final partial groups.

    O(input + output cells) time, O(1) scratch. Empty counts give zero.
    Invalid windows, unrepresentable size or overflow raise unchanged.
    """
    var r = h.row_axis()
    var c = h.column_axis()
    var result = _empty_crop(r, c, rows, columns)
    for i in range(-1, len(r) + 1):
        var target = rows.index(i)
        for j in range(-1, len(c) + 1):
            result._add(target, columns.index(j), h.count(i, j), policy)
    return result^


def crop_and_rebin(
    h: SparseHistogram2D,
    rows: BinWindow,
    columns: BinWindow,
    policy: ExcludedMass,
) raises -> HistogramCrop:
    """Group a borrowed sparse table in O(live + output cells) time.

    Same checked policies and O(1) scratch as dense input. Empty cells
    contribute zero without scanning the full Cartesian product.
    """
    var result = _empty_crop(h.row_axis(), h.column_axis(), rows, columns)
    for cell in h.occupied():
        result._add(
            rows.index(cell.row), columns.index(cell.column), cell.count, policy
        )
    return result^
