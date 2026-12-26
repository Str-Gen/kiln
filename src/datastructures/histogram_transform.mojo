"""Ordered projection and cropping of owned, fixed-rank histograms."""

from std.collections import Array
from std.math import iota

from .histogram_crop import BinWindow, ExcludedMass
from .histogram_nd import (
    Histogram,
    HistogramAccumulator,
    HistogramAxis,
    HistogramError,
)


@fieldwise_init
struct HistogramReduction[rank: Int, P: HistogramAccumulator](
    Copyable, Movable
):
    """Independent reduced histogram and the summary of all discarded cells."""

    var bins: Histogram[Self.rank, Self.P]
    var discarded: Self.P.Output


@inline(.always)
def _merge_cells[
    P: HistogramAccumulator,
    r: Int,
    k: Int,
    //,
    w: Int,
](
    h: Histogram[r, P],
    mut dst: Histogram[k, P],
    first: Int,
    slots: SIMD[.int, w],
    mut lost: P.Cell,
) raises HistogramError:
    # Preserve the source order even when several lanes feed one cell.
    for lane in range(w):
        var slot = Int(slots[lane])
        var cell = h._cells._data[first + lane]
        if slot < 0:
            lost = P.merge(lost, cell)
        else:
            dst._cells._data[slot] = P.merge(dst._cells._data[slot], cell)


def _copy_row[
    P: HistogramAccumulator, r: Int, k: Int, //, width: Int
](
    h: Histogram[r, P],
    mut dst: Histogram[k, P],
    first: Int,
    columns: Int,
    base: Int,
    stride: Int,
    mut lost: P.Cell,
) raises HistogramError:
    var j = 0
    comptime if width > 1:
        while j <= columns - width:
            var slots = iota[.int, width](j) * stride + base
            _merge_cells[width](h, dst, first + j, slots, lost)
            j += width
    while j < columns:
        _merge_cells[1](h, dst, first + j, base + j * stride, lost)
        j += 1


def project_histogram[
    P: HistogramAccumulator, r: Int, k: Int, //, width: Int = 1
](h: Histogram[r, P], axes: Array[Int, k]) raises HistogramError -> Histogram[
    k, P
]:
    """Sum into a new histogram retaining the specified axes in order.

    Require a nonempty selection of distinct, in-range axes. Include all
    stored flows. A merge error leaves the source unchanged. For s input
    cells use O(r*s) time and O(r+k+width) scratch besides the output.
    """
    comptime assert k > 0, "project at least one axis"
    comptime assert width in (1, 2, 4, 8, 16), "invalid histogram width"
    var seen = Array[Bool, r](fill=False)
    var selected = Array[HistogramAxis, k](fill=h._axes[0])
    for d in range(k):
        var i = axes[d]
        if i < 0 or i >= r or seen[i]:
            raise HistogramError.invalid_projection
        seen[i] = True
        selected[d] = h._axes[i]
    var result = Histogram[k, P](selected)
    var steps = Array[Int, r](fill=0)
    for d in range(k):
        steps[axes[d]] = result._cells._layout.step[d]
    var columns = h._axes[r - 1].extent()
    var lost = P.empty()
    var row = 0
    while row < len(h):
        var base = 0
        for d in range(r - 1):
            if steps[d]:
                var slot = (
                    row // h._cells._layout.step[d]
                ) % h._cells._layout.shape[d]
                base += slot * steps[d]
        _copy_row[width](h, result, row, columns, base, steps[r - 1], lost)
        row += columns
    return result^


def _reduced_slot(
    axis: HistogramAxis, window: BinWindow, mode: ExcludedMass, pos: Int
) -> Int:
    var low = Int(axis.has_underflow())
    var delta = pos - low - window._begin
    if delta < 0:
        return (
            0 if axis.has_underflow() and mode == ExcludedMass.to_flows else -1
        )
    if delta >= len(axis) * window._factor:
        return (
            len(axis) + low if axis.has_overflow()
            and mode == ExcludedMass.to_flows else -1
        )
    return low + delta // window._factor


def reduce_histogram[
    P: HistogramAccumulator, r: Int, //, width: Int = 1
](
    h: Histogram[r, P],
    windows: Array[BinWindow, r],
    modes: Array[ExcludedMass, r],
) raises HistogramError -> HistogramReduction[r, P]:
    """Group each axis using the full groups in its half-open bin window.

    Require an in-bounds window with at least one complete group per
    axis. Incomplete final groups count as high exclusions. Discard a
    cell once if any axis requests discarding it or lacks its flow.
    Otherwise merge into the resulting regular or flow cell. Consume
    in row-major order. A failure changes no input. Use O(r*s) work and
    O(r+width) scratch for s source cells, besides the independent output.
    """
    comptime assert width in (1, 2, 4, 8, 16), "invalid histogram width"
    var axes = h._axes.copy()
    for d in range(r):
        var window = windows[d]
        var groups = (window._end - window._begin) // window._factor
        if window._end > len(axes[d]) or groups == 0:
            raise HistogramError.invalid_window
        # The new full groups fit in the original regular bins.
        axes[d]._first += window._begin * axes[d]._factor
        axes[d]._factor *= window._factor
        axes[d]._bins = groups
    var dst = Histogram[r, P](axes)
    var lost = P.empty()
    var columns = h._axes[r - 1].extent()
    var row = 0
    while row < len(h):
        var base = 0
        for d in range(r - 1):
            var pos = (
                row // h._cells._layout.step[d]
            ) % h._cells._layout.shape[d]
            var target = _reduced_slot(axes[d], windows[d], modes[d], pos)
            if target < 0:
                base = -1
                break
            base += target * dst._cells._layout.step[d]
        if base < 0:
            _copy_row[width](h, dst, row, columns, -1, 0, lost)
        else:
            var axis = axes[r - 1]
            var window = windows[r - 1]
            var mode = modes[r - 1]
            var low = Int(axis.has_underflow())
            var first = window._begin + low
            var stop = first + len(axis) * window._factor
            var left = (
                base if axis.has_underflow()
                and mode == ExcludedMass.to_flows else -1
            )
            _copy_row[width](h, dst, row, first, left, 0, lost)
            var slot = base + low
            var j = first
            while j < stop:
                _copy_row[width](h, dst, row + j, window._factor, slot, 0, lost)
                j += window._factor
                slot += 1
            var right = (
                slot if axis.has_overflow()
                and mode == ExcludedMass.to_flows else -1
            )
            _copy_row[width](h, dst, row + stop, columns - stop, right, 0, lost)
        row += columns
    return HistogramReduction[r, P](dst^, P.result(lost))


def reduce_histogram[
    P: HistogramAccumulator, r: Int, //, width: Int = 1
](
    h: Histogram[r, P],
    windows: Array[BinWindow, r],
    mode: ExcludedMass = ExcludedMass.to_flows,
) raises HistogramError -> HistogramReduction[r, P]:
    """Apply one exclusion mode to every axis. Default to enabled flows."""
    return reduce_histogram[width](
        h, windows, Array[ExcludedMass, r](fill=mode)
    )
