"""Bandwidth and profile of an undirected graph in a supplied order."""

from std.collections import ImmSpan
from .permutation import PermutationError, invert_permutation
from .simple_undirected_graph import SimpleUndirectedGraph
from .vertex_property import _check_layout_width


@fieldwise_init
struct BandwidthProfile(Copyable, Movable):
    """Owned spans indexed by vertex, maximum span and sum of spans plus V.

    Independent copies cost O(V+1). Editing spans leaves the summaries
    unchanged.
    """

    var spans: List[Int]
    var bandwidth: Int
    var profile: Int


def _positions(
    g: SimpleUndirectedGraph, order: ImmSpan[Int, _]
) raises PermutationError -> List[Int]:
    if len(order) != g.vertex_count():
        raise PermutationError.length_mismatch
    return invert_permutation(order)


def _row_extent[
    width: Int, upper: Bool
](row: ImmSpan[Int, _], positions: ImmSpan[Int, _], center: Int) -> Tuple[
    Int, Int
]:
    # The diagonal belongs to every row, including those of isolates.
    var lo = center
    var hi = center
    var i = 0
    comptime if width > 1:
        if len(row) >= width:
            var ids = row.unsafe_ptr()
            var perm = positions.unsafe_ptr()
            var low = SIMD[.int, width](center)
            var high = low
            while i <= len(row) - width:
                # SAFETY: this is a full group of graph neighbors. Every
                # ID belongs to the validated position map of this graph.
                var v = ids.unsafe_load[width=width](i)
                var p = perm.unsafe_gather[width=width](v)
                low = p.lt(low).select(p, low)
                comptime if upper:
                    high = p.gt(high).select(p, high)
                i += width
            lo = Int(low.reduce_min())
            comptime if upper:
                hi = Int(high.reduce_max())
    while i < len(row):
        var p = positions[row[i]]
        lo = min(lo, p)
        comptime if upper:
            hi = max(hi, p)
        i += 1
    return lo, hi


def _vertex_bandwidth[
    width: Int
](g: SimpleUndirectedGraph, u: Int, positions: ImmSpan[Int, _]) raises -> Int:
    var center = positions[u]
    var (lo, hi) = _row_extent[width, True](g.neighbors(u), positions, center)
    return max(hi - center, center - lo)


def graph_bandwidth[
    width: Int = 1
](g: SimpleUndirectedGraph, order: ImmSpan[Int, _]) raises -> BandwidthProfile:
    """Summarize edge spans for a permutation with order[position]=vertex.

    Reject a length mismatch, invalid or repeated vertex, or profile
    exceeding Int. Empty gives two zeros and no spans. An isolate
    contributes one to the profile. Borrow both inputs unchanged.
    O(1+V+E) time and O(1+V) space. Width is 1, 2, 4, 8 or 16.
    """
    _check_layout_width[width]()
    var positions = _positions(g, order)
    var n = len(positions)
    var spans = List[Int](capacity=n)
    var peak = 0
    var profile = n
    for u in range(n):
        var span = _vertex_bandwidth[width](g, u, positions)
        if span > Int.max - profile:
            raise Error("bandwidth profile exceeds Int")
        profile += span
        peak = max(peak, span)
        spans.append(span)
    return BandwidthProfile(spans^, peak, profile)
