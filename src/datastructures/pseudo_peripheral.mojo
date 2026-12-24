"""Pseudo-peripheral seeds for the Cuthill–McKee ordering heuristic."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from ._lane_mask import _lane_mask
from .cuthill_mckee import CuthillMcKeeOrder, cuthill_mckee
from .simple_undirected_graph import SimpleUndirectedGraph
from .vertex_property import _check_layout_width


def _discover[
    width: Int
](
    row: ImmSpan[Int, _],
    epoch: Int,
    mut stamps: List[Int],
    mut queue: List[Int],
    mut used: Int,
):
    var i = 0
    comptime if width > 1:
        var ids = row.unsafe_ptr()
        var seen = stamps.unsafe_ptr()
        while i <= len(row) - width:
            # SAFETY: a full group in a simple row contains distinct
            # valid vertex IDs and stamps has one slot per vertex.
            var group = ids.unsafe_load[width=width](i)
            var old = seen.unsafe_gather[width=width](group)
            var fresh = old.ne(epoch)
            if fresh.reduce_or():
                # SAFETY: all stores are disjoint. Already visited
                # neighbors in the block receive their current stamp.
                seen.unsafe_scatter[width=width](
                    group, SIMD[.int, width](epoch)
                )
                if fresh.reduce_and():
                    # SAFETY: these vertices are distinct and fresh.
                    # At most V entries fit in the traversal, so
                    # used+width <= len(queue).
                    queue.unsafe_ptr().unsafe_store[width=width](used, group)
                    used += width
                else:
                    var bits = _lane_mask(fresh)
                    while bits:
                        var lane = Int(count_trailing_zeros(bits))
                        queue[used] = Int(group[lane])
                        used += 1
                        bits &= bits - 1
            i += width
    while i < len(row):
        var v = row[i]
        if stamps[v] != epoch:
            stamps[v] = epoch
            queue[used] = v
            used += 1
        i += 1


def _layer_candidate[
    width: Int
](
    g: SimpleUndirectedGraph,
    root: Int,
    epoch: Int,
    mut stamps: List[Int],
    mut queue: List[Int],
) raises -> Tuple[Int, Int, Int]:
    var used = 1
    queue[0] = root
    stamps[root] = epoch
    var first = 0
    var depth = 0
    while True:
        var end = used
        for i in range(first, end):
            var u = queue[i]
            _discover[width](g.neighbors(u), epoch, stamps, queue, used)
        if used == end:
            break
        first = end
        depth += 1
    var best = queue[first]
    var degree = g.degree(best)
    for i in range(first + 1, used):
        var d = g.degree(queue[i])
        if d < degree:
            degree = d
            best = queue[i]
    return depth, best, used


def pseudo_peripheral_starts[
    width: Int = 1
](g: SimpleUndirectedGraph) raises -> List[Int]:
    """Return one owned starting ID per component in first-ID order.

    Start at its least ID. Use the first minimum-degree vertex in
    the farthest BFS layer until eccentricity stops increasing.
    Ties follow graph neighbor order. Empty gives an empty list.
    Borrow without mutation. Use O(1+V) space and O(1+V+sum of
    (D+2)(v+e)) time over components with diameter D, v vertices
    and e edges. Width is 1, 2, 4, 8 or 16.
    """
    _check_layout_width[width]()
    var starts = List[Int]()
    var stamps = List[Int](length=g.vertex_count(), fill=-1)
    var queue = List[Int](length=g.vertex_count(), fill=0)
    var epoch = 0
    for seed in range(g.vertex_count()):
        if stamps[seed] >= 0:
            continue
        if not g.degree(seed):
            starts.append(seed)
            continue
        var here = seed
        var previous = -1
        var upper = g.vertex_count()
        while True:
            var (depth, candidate, count) = _layer_candidate[width](
                g, here, epoch, stamps, queue
            )
            # At most v+1 passes for v vertices, including the final
            # tie. Two stamps per vertex fit the graph's storage bound.
            epoch += 1
            if depth <= previous:
                break
            previous = depth
            here = candidate
            # A shortest path is simple. Via this root every pair
            # is also at distance <= twice its eccentricity. Once
            # a bound is reached the next search cannot improve.
            upper = min(upper, min(count - 1, 2 * depth))
            if depth == upper:
                break
        starts.append(here)
    return starts^


def auto_cuthill_mckee[
    width: Int = 1
](
    g: SimpleUndirectedGraph, *, reverse: Bool = True
) raises -> CuthillMcKeeOrder:
    """Compute an owned ordering from pseudo-peripheral seeds.

    Reverse the whole order by default. Borrow g unchanged. Empty
    yields empty maps and zero widths. Add O(1+E+V log(V+1)) work
    and O(1+V) space to pseudo_peripheral_starts, with the same widths.
    """
    var starts = pseudo_peripheral_starts[width](g)
    return cuthill_mckee(g, starts, reverse=reverse)
