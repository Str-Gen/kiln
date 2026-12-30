"""Dense mixed-axis histograms. See docs/mixed-histogram.md."""

from std.collections import Array
from std.utils.fast_div import FastDiv
from .binning_axis import BinningAxis
from .histogram_nd import HistogramError, HistogramAccumulator, CountBins
from .histogram_crop import ExcludedMass
from .rebinned_histogram import RebinRemainder
from .mixed_axes import MixedAxes
from .multi_array import MultiArray
from .dynamic_bitset import DynamicBitSet


def _fold_row[
    P: HistogramAccumulator, width: Int
](
    initial: P.Cell, src: List[P.Cell], start: Int, n: Int
) raises HistogramError -> P.Cell:
    # Accumulate in a local cell, even for width one. The destination
    # already contains the contribution of every previous row.
    var result = initial
    var i = 0
    comptime if P == CountBins and width > 1:
        if n >= width:
            # Counts are nonnegative. The exact sum fits iff every
            # partial sum fits, in any grouping. Check both levels.
            var lanes = SIMD[DType.uint64, width](0)
            var ptr = rebind[List[UInt64]](src).unsafe_ptr()
            while i <= n - width:
                # The caller supplies n elements starting at start.
                var v = ptr.unsafe_load[width=width, alignment=8](start + i)
                var total = lanes + v
                if total.lt(lanes).reduce_or():
                    raise HistogramError.count_overflow
                lanes = total
                i += width
            comptime for j in range(width):
                result = P.merge(result, rebind[P.Cell](lanes[j]))
    while i < n:
        result = P.merge(result, src[start + i])
        i += 1
    return result


def _merge_row[
    P: HistogramAccumulator, width: Int
](
    mut dest: List[P.Cell], pos: Int, src: List[P.Cell], start: Int, n: Int
) raises HistogramError:
    # Internal callers prove both contiguous slices fit in disjoint tables.
    # Only independent count cells can be added in parallel.
    comptime assert width in (1, 2, 4, 8, 16), "unsupported merge width"
    var i = 0
    comptime if P == CountBins and width > 1:
        var a = rebind[List[UInt64]](dest).unsafe_ptr()
        var b = rebind[List[UInt64]](src).unsafe_ptr()
        while i <= n - width:
            var x = a.unsafe_load[width=width, alignment=8](pos + i)
            var y = b.unsafe_load[width=width, alignment=8](start + i)
            var z = x + y
            if z.lt(x).reduce_or():
                raise HistogramError.count_overflow
            a.unsafe_store[width=width, alignment=8](pos + i, z)
            i += width
    while i < n:
        dest[pos + i] = P.merge(dest[pos + i], src[start + i])
        i += 1


def _permute_cells[
    P: HistogramAccumulator, rank: Int
](
    mut cells: List[P.Cell], shape: Array[Int, rank], steps: Array[Int, rank]
) raises:
    if len(cells) <= 1:
        return
    # Axes with the same suffix strides form indivisible contiguous
    # blocks. Singleton axes contribute no offset in either layout.
    var block = 1
    var rank_left = rank
    for d in range(rank - 1, -1, -1):
        if shape[d] > 1 and steps[d] != block:
            break
        block *= shape[d]
        rank_left -= 1
    if not rank_left:
        return
    var count = len(cells) // block
    var seen = DynamicBitSet(count)
    var target = Array[Int, rank](fill=0)
    comptime Divisor = FastDiv[.uint64]
    comptime U = Scalar[Divisor.uint_type]
    var radix = Array[Divisor, rank](fill=Divisor(1))
    for d in range(rank_left):
        target[d] = steps[d] // block
        radix[d] = Divisor(shape[d])
    for start in range(count):
        if seen.test(start):
            continue
        var j = start
        var held = cells[start * block]
        while True:
            seen.set(j)
            var next_pos = 0
            var old = j
            for d in range(rank_left - 1, 0, -1):
                var q = Int(U(old) / radix[d])
                next_pos += (old - q * shape[d]) * target[d]
                old = q
            next_pos += old * target[0]
            if block == 1:
                var saved = cells[next_pos]
                cells[next_pos] = held
                held = saved
            elif next_pos != start:
                # The start block plays the role of the single held cell.
                for k in range(block):
                    var a = start * block + k
                    var b = next_pos * block + k
                    var saved = cells[b]
                    cells[b] = cells[a]
                    cells[a] = saved
            j = next_pos
            if j == start:
                break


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
        var dims = Self._shape(axes, flows)
        self._schema = axes^
        self._flows = flows.copy()
        try:
            self._cells = Self._Storage(dims, fill=Self.P.empty())
        except:
            raise HistogramError.storage_bounds

    @staticmethod
    def _shape(
        axes: Self.Schema, flows: Self.Flows
    ) raises HistogramError -> Self.Indices:
        var dims = axes.bins()
        comptime for d in range(Self.rank):
            var flags = flows[d]
            if dims[d] < 0 or (flags.underflow and not Self.Axes[d].ordered):
                raise HistogramError.invalid_axis
            var extra = Int(flags.underflow) + Int(flags.overflow)
            if dims[d] > Int.max - extra:
                raise HistogramError.storage_bounds
            dims[d] += extra
        return dims^

    def __len__(self) -> Int:
        """Return the number of stored cells, including flows, in O(1)."""
        return len(self._cells)

    def shape(self) -> Self.Indices:
        """Copy physical extents in O(rank)."""
        return self._cells._layout.shape.copy()

    def bins(self) -> Self.Indices:
        """Copy regular counts in O(rank)."""
        return self._schema.bins()

    def bin_range(self, d: Int) raises HistogramError -> Tuple[Int, Int]:
        """Original half-open regular window for a valid dimension in O(1)."""
        if d < 0 or d >= Self.rank:
            raise HistogramError.invalid_axis
        return self._schema._first[d], self._schema._stop[d]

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
        comptime for d in range(Self.rank):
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

    @inline(.always)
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

    def compatible(self, other: Self) -> Bool:
        """Compare axis definitions, windows, grouping and actual flow flags.

        Require Equatable classifiers. O(rank) plus classifier equality.
        Only metadata is read. Empty tables follow the same rules.
        """
        comptime for d in range(Self.rank):
            comptime assert conforms_to(
                Self.Axes[d], Equatable
            ), "mixed merge requires equatable axes"
            if (
                self._flows[d].underflow != other._flows[d].underflow
                or self._flows[d].overflow != other._flows[d].overflow
                or self._schema._first[d] != other._schema._first[d]
                or self._schema._stop[d] != other._schema._stop[d]
                or self._schema._group[d] != other._schema._group[d]
                or self._schema._sizes[d] != other._schema._sizes[d]
                or not (self._schema._axes[d] == other._schema._axes[d])
            ):
                return False
        return True

    def merged[width: Int = 1](self, other: Self) raises HistogramError -> Self:
        """Append matching summaries to an independent copy of this table.

        Require compatible axes, else invalid_axis. Allow self-merge.
        Leave both inputs unchanged on all paths. O(rank+s) work and
        storage plus classifier comparison and copying for s cells.
        """
        if not self.compatible(other):
            raise HistogramError.invalid_axis
        var dst = self.copy()
        _merge_row[Self.P, width](
            dst._cells._data, 0, other._cells._data, 0, len(self)
        )
        return dst^

    def total(self) raises HistogramError -> Self.P.Output:
        """Merge every stored cell in row-major order, starting at empty.

        O(s) merges and O(1) scratch. Propagate merge errors without mutation.
        """
        var a = Self.P.empty()
        for cell in self._cells._data:
            a = Self.P.merge(a, cell)
        return Self.P.result(a)

    def slice[
        d: Int, width: Int = 1
    ](
        self, begin: Int, end: Int, mode: ExcludedMass = ExcludedMass.to_flows
    ) raises HistogramError -> Tuple[Self, Self.P.Output]:
        """Keep [begin,end) regular bins of axis d, reporting discarded mass.

        Require 0 <= begin < end <= current bin count. Include the old
        flows in the excluded set. Either merge into enabled flows or
        discard. O(rank+s) time plus axis copies and result storage.
        Errors leave the source unchanged. See docs/mixed-histogram.md.
        """
        comptime assert 0 <= d < Self.rank, "invalid slice dimension"
        if begin < 0 or begin >= end or end > self._schema._sizes[d]:
            raise HistogramError.invalid_window
        return self._reduce[d, width](begin, end, 1, mode)

    def coarsen[
        d: Int, width: Int = 1
    ](self, factor: Int) raises HistogramError -> Self:
        """Group consecutive regular bins of axis d, preserving both flows.

        Require a positive factor dividing the current bin count, else
        invalid_window. Zero regular bins stay empty. Return an independent
        table, in O(rank+s) work and space plus classifier copies for s
        stored cells. Merge errors leave the input unchanged.
        """
        comptime assert 0 <= d < Self.rank, "invalid coarsening dimension"
        var n = self._schema._sizes[d]
        if factor <= 0 or n % factor != 0:
            raise HistogramError.invalid_window
        if n == 0:
            return self.copy()
        var (result, _) = self._reduce[d, width](
            0, n, factor, ExcludedMass.to_flows
        )
        return result^

    def rebin[
        d: Int, width: Int = 1
    ](
        self,
        factor: Int,
        remainder: RebinRemainder = RebinRemainder.keep,
        mode: ExcludedMass = ExcludedMass.to_flows,
    ) raises HistogramError -> Tuple[Self, Self.P.Output]:
        """Group consecutive regular bins and report discarded summaries.

        Keep a partial final group, exclude it or require exact division.
        Reject nonpositive factors or inexact required groups with
        invalid_window. Route exclusions and old flows to enabled flows or
        discard. Empty regular axes are allowed. As coarsen, O(rank+s)
        work and space plus classifier copies. The input never changes.
        """
        comptime assert 0 <= d < Self.rank, "invalid rebin dimension"
        if factor <= 0:
            raise HistogramError.invalid_window
        var n = self._schema._sizes[d]
        var rest = n % factor
        if rest:
            if remainder == RebinRemainder.require_exact:
                raise HistogramError.invalid_window
            if remainder == RebinRemainder.to_overflow:
                n -= rest
        return self._reduce[d, width](0, n, factor, mode)

    def _reduce[
        d: Int, width: Int
    ](
        self, begin: Int, end: Int, factor: Int, mode: ExcludedMass
    ) raises HistogramError -> Tuple[Self, Self.P.Output]:
        var axes = self._schema.copy()
        axes._windowed = True
        var step = axes._group[d]
        if end < axes._sizes[d]:
            axes._stop[d] = axes._first[d] + end * step
        axes._first[d] += begin * step
        var count = end - begin
        var size = count // factor + Int(count % factor != 0)
        # With at least two groups, the second group starts strictly
        # inside the original window. Otherwise the factor can be Int.max.
        var span = axes._stop[d] - axes._first[d]
        axes._group[d] = step * factor if size > 1 else max(1, span)
        axes._sizes[d] = size
        var dst = Self(axes^, self._flows)
        var lost = Self.P.empty()
        if len(self):
            var stride = self._cells._layout.step[d]
            var extent = self._cells._layout.shape[d]
            var kept = dst._cells._layout.shape[d]
            var low = Int(self._flows[d].underflow)
            # Each physical coordinate on d owns one contiguous suffix
            # per prefix. Traverse prefixes, then d, then the suffix.
            for row in range(len(self) // (extent * stride)):
                var i = 0
                while i < extent:
                    var start = (row * extent + i) * stride
                    var j = i - low
                    var target = -1
                    if begin <= j < end:
                        target = (j - begin) // factor + low
                        if stride == 1 and factor > 1:
                            var n = min(factor, end - j)
                            var slot = row * kept + target
                            dst._cells._data[slot] = _fold_row[Self.P, width](
                                dst._cells._data[slot],
                                self._cells._data,
                                start,
                                n,
                            )
                            i += n
                            continue
                    elif mode == ExcludedMass.to_flows:
                        if Self.Axes[d].ordered and j < begin:
                            target = low - 1
                        else:
                            target = low + size
                    if 0 <= target < kept:
                        _merge_row[Self.P, width](
                            dst._cells._data,
                            (row * kept + target) * stride,
                            self._cells._data,
                            start,
                            stride,
                        )
                    else:
                        lost = _fold_row[Self.P, width](
                            lost, self._cells._data, start, stride
                        )
                    i += 1
        return dst^, Self.P.result(lost)

    comptime _Axis[d: Int]: BinningAxis = Self.Axes[d]
    comptime Selection[*dims: Int] = MixedHistogram[
        *dims.MapToType[Self._Axis](), P=Self.P
    ]

    def _selection[
        *dims: Int
    ](self) -> Tuple[Self.Selection[*dims].Schema, Self.Selection[*dims].Flows]:
        comptime assert dims.length > 0, "select at least one dimension"
        comptime for i in range(dims.length):
            comptime assert (
                0 <= dims[i] < Self.rank
            ), "invalid projection dimension"
            comptime for j in range(i):
                comptime assert (
                    dims[i] != dims[j]
                ), "duplicate projection dimension"
        comptime R = Self.Selection[*dims]
        comptime Selected = Tuple[*R.Axes]
        var chosen = Selected(
            init_with=lambda [i: Int]() -> Selected.Ts[i]: rebind[
                Selected.Ts[i]
            ](self._schema._axes[dims[i]]).copy()
        )
        var axes = R.Schema(chosen^)
        axes._windowed = self._schema._windowed
        var flags = R.Flows(fill=FlowBins(False, False))
        comptime for i in range(dims.length):
            axes._first[i] = self._schema._first[dims[i]]
            axes._stop[i] = self._schema._stop[dims[i]]
            axes._group[i] = self._schema._group[dims[i]]
            axes._sizes[i] = self._schema._sizes[dims[i]]
            flags[i] = self._flows[dims[i]]
        return axes^, flags^

    def __init__(
        out self,
        var axes: Self.Schema,
        flows: Self.Flows,
        *,
        var _storage: List[Self.P.Cell],
    ) raises HistogramError:
        # Internal ownership transfer. Recheck shape and exact storage
        # length without allocating a second cell table.
        var dims = Self._shape(axes, flows)
        self._schema = axes^
        self._flows = flows.copy()
        try:
            self._cells = Self._Storage(dims, _storage^)
        except:
            raise HistogramError.storage_bounds

    def permute[
        *dims: Int
    ](var self) raises HistogramError -> Self.Selection[*dims]:
        """Consume this table and permute all axes, reusing cell storage.

        Supply every dimension exactly once. Copy classifiers. Move every
        stored cell, including flows, without calling the merge policy.
        O(rank*(1+s)) time plus copies and ceil(s/64) temporary words
        for s cells. See docs/mixed-transforms.md.
        """
        comptime assert (
            dims.length == Self.rank
        ), "permutation must use every axis"
        comptime R = Self.Selection[*dims]
        var (axes, flags) = self._selection[*dims]()
        var shape = self.shape()
        var data = List[Self.P.Cell]()
        swap(data, self._cells._data)
        var dst = R(axes^, flags, _storage=data^)
        var steps = Self.Indices(fill=0)
        comptime for i in range(dims.length):
            steps[dims[i]] = dst._cells._layout.step[i]
        try:
            _permute_cells[Self.P, Self.rank](dst._cells._data, shape, steps)
        except:
            raise HistogramError.storage_bounds
        return dst^

    def project[
        *dims: Int, width: Int = 1
    ](self, *, inner: Bool = False) raises HistogramError -> Self.Selection[
        *dims
    ]:
        """Keep distinct dimensions in the requested order, summing the rest.

        Require a nonempty selection. Set inner to drop source cells
        with any flow index. Copy selected axes, retaining windows and
        flags. Merge in source order without mutation, even on failure.
        See docs/mixed-histogram.md for bounds and examples.
        """
        comptime R = Self.Selection[*dims]
        var (axes, flags) = self._selection[*dims]()
        var dst = R(axes^, flags)
        if not len(self):
            return dst^
        var steps = Self.Indices(fill=0)
        comptime for i in range(dims.length):
            steps[dims[i]] = dst._cells._layout.step[i]

        # A dropped axis has zero destination stride. Restrict each
        # physical range before traversal so inner rows contain no flows.
        var lo = Self.Indices(fill=0)
        var hi = self.shape()
        var src = 0
        var pos = 0
        ref step = self._cells._layout.step
        if inner:
            for d in range(Self.rank):
                lo[d] = Int(self._flows[d].underflow)
                hi[d] -= Int(self._flows[d].overflow)
                if lo[d] == hi[d]:
                    return dst^
                src += lo[d] * step[d]
                pos += lo[d] * steps[d]

        comptime last = Self.rank - 1
        # Omit singleton axes. All remaining radices are at least two,
        # so the total number of carries is linear in the row count.
        var active = Self.Indices(fill=0)
        var count = 0
        for d in range(last):
            if hi[d] - lo[d] > 1:
                active[count] = d
                count += 1
        var index = lo.copy()
        var n = hi[last] - lo[last]
        while True:
            if steps[last] == 1:
                _merge_row[Self.P, width](
                    dst._cells._data, pos, self._cells._data, src, n
                )
            elif steps[last] == 0:
                dst._cells._data[pos] = _fold_row[Self.P, width](
                    dst._cells._data[pos], self._cells._data, src, n
                )
            else:
                for i in range(n):
                    var k = pos + i * steps[last]
                    dst._cells._data[k] = Self.P.merge(
                        dst._cells._data[k], self._cells._data[src + i]
                    )
            # Carry over prefix axes, resetting exhausted coordinates
            # directly to the lower bound without forming one-past offsets.
            var i = count - 1
            while i >= 0:
                var d = active[i]
                if index[d] < hi[d] - 1:
                    index[d] += 1
                    src += step[d]
                    pos += steps[d]
                    break
                src -= (index[d] - lo[d]) * step[d]
                pos -= (index[d] - lo[d]) * steps[d]
                index[d] = lo[d]
                i -= 1
            if i < 0:
                break
        return dst^
