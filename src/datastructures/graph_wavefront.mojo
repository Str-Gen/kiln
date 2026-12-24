"""Active rows by elimination position in a simple undirected graph."""

from std.collections import ImmSpan
from std.math import sqrt
from ._compensated import _Compensated
from .graph_bandwidth import _positions, _row_extent
from .monoid import IntSum
from .scan import inclusive_scan
from .simple_undirected_graph import SimpleUndirectedGraph
from .vertex_property import _check_layout_width


@fieldwise_init
struct Wavefront(Copyable, Movable):
    """Owned active counts by position, peak, mean and root mean square.

    Independent copies take O(V+1). Editing counts leaves the summaries
    unchanged.
    """

    var counts: List[Int]
    var peak: Int
    var mean: Float64
    var rms: Float64


def _measures[width: Int](var counts: List[Int]) -> Wavefront:
    var peak = 0
    var total = _Compensated()
    var squares = _Compensated()
    var i = 0
    comptime if width > 1:
        var p = counts.unsafe_ptr()
        var maxima = SIMD[.int, width](0)
        while i <= len(counts) - width:
            # SAFETY: i+width <= len(counts), natural element alignment.
            var v = p.unsafe_load[width=width](i)
            maxima = v.gt(maxima).select(v, maxima)
            var f = v.cast[.float64]()
            total.add(f.reduce_add())
            squares.add((f * f).reduce_add())
            i += width
        peak = Int(maxima.reduce_max())
    while i < len(counts):
        var value = counts[i]
        peak = max(peak, value)
        var x = Float64(value)
        total.add(x)
        squares.add(x * x)
        i += 1
    var n = Float64(max(1, len(counts)))
    return Wavefront(
        counts^, peak, total.value() / n, sqrt(squares.value() / n)
    )


def graph_wavefront[
    width: Int = 1
](g: SimpleUndirectedGraph, order: ImmSpan[Int, _]) raises -> Wavefront:
    """Count active rows at each position in order[position]=vertex.

    Include the current vertex and each later vertex adjacent to the
    prefix through that position. Reject wrong length, out-of-range or
    repeated vertices. Empty gives no counts and all summaries zero.
    Borrow without mutation. O(1+V+E) time and O(1+V) extra space,
    including results. Width is 1, 2, 4, 8 or 16.
    """
    _check_layout_width[width]()
    var positions = _positions(g, order)
    var n = len(positions)
    # A row's active interval ends at its own position, so exactly
    # one row leaves before each position except the first.
    var changes = List[Int](length=n, fill=-1)
    if n:
        changes[0] = 0
    for u in range(n):
        var (lo, _) = _row_extent[width, False](
            g.neighbors(u), positions, positions[u]
        )
        changes[lo] += 1
    return _measures[width](inclusive_scan[IntSum, width](changes))
