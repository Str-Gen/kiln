"""Sloan's wavefront heuristic, with an indexed queue and deterministic ties."""

from std.collections import ImmSpan
from .indexed_priority_queue import IndexedPriorityQueue
from .pseudo_peripheral import (
    _discover,
    _layer_candidate,
    pseudo_peripheral_starts,
)
from .simple_undirected_graph import SimpleUndirectedGraph
from .vertex_property import _check_layout_width


@fieldwise_init
struct SloanOrder(Copyable, Movable):
    """Owned order[position] and inverse[vertex]. Deep copy costs O(V+1).

    Caller edits can break the permutation and inversion invariants.
    """

    var order: List[Int]
    var inverse: List[Int]


def _priorities[
    width: Int
](
    g: SimpleUndirectedGraph,
    end: Int,
    mut seen: List[Int],
    mut queue: List[Int],
    mut keys: List[Int],
) raises:
    # Each vertex belongs to exactly one BFS. Only the current component
    # receives initial keys. Store negated priorities for a min-heap.
    var first = 0
    var used = 1
    queue[0] = end
    seen[end] = 1
    var depth = 0
    while first < used:
        var stop = used
        for i in range(first, stop):
            var v = queue[i]
            var row = g.neighbors(v)
            keys[v] = 2 * (len(row) + 1) - depth
            _discover[width](row, 1, seen, queue, used)
        first = stop
        depth += 1


# States progress from unseen to queued, active and numbered. A queued
# vertex can also be chosen directly, skipping its active state.
comptime _UNSEEN = UInt8(0)
comptime _QUEUED = UInt8(1)
comptime _ACTIVE = UInt8(2)
comptime _NUMBERED = UInt8(3)


def _promote(
    v: Int,
    mut state: List[UInt8],
    mut keys: List[Int],
    mut heap: IndexedPriorityQueue[Int],
) raises:
    if state[v] == _NUMBERED:
        return
    keys[v] -= 2
    if state[v] == _UNSEEN:
        state[v] = _QUEUED
        heap.insert(v, keys[v])
    else:
        heap.change_priority(v, keys[v])


def sloan_ordering[
    width: Int = 1
](
    g: SimpleUndirectedGraph, endpoints: ImmSpan[Tuple[Int, Int], _]
) raises -> SloanOrder:
    """Order one component per (start,end) pair, in supplied order.

    Require exactly one valid pair per component. Endpoints may coincide.
    Empty accepts an empty span. Borrow both inputs unchanged. Maximize
    distance from end minus twice one plus degree, then update priorities
    as the front advances. Break equal priorities by least vertex ID.
    O(1+(V+E)log(V+1)) aggregate time and O(1+V) space including results.
    Width 1, 2, 4, 8 or 16 affects only BFS discovery.
    """
    _check_layout_width[width]()
    var n = g.vertex_count()
    if len(endpoints) > n:
        raise Error("too many Sloan components")
    var heap = IndexedPriorityQueue[Int](n)
    var state = List[UInt8](length=n, fill=_UNSEEN)
    var keys = List[Int](length=n, fill=0)
    var queue = List[Int](length=n, fill=0)
    var seen = List[Int](length=n, fill=0)
    var order = List[Int](capacity=n)
    var inverse = List[Int](length=n, fill=-1)
    for start, end in endpoints:
        if start < 0 or end < 0 or start >= n or end >= n:
            raise Error("invalid Sloan endpoint")
        if seen[start] or seen[end]:
            raise Error("repeated Sloan component")
        _priorities[width](g, end, seen, queue, keys)
        if not seen[start]:
            raise Error("Sloan endpoints must be connected")
        heap.insert(start, keys[start])
        state[start] = _QUEUED
        while len(heap):
            var u = heap.pop_min().id
            if state[u] == _QUEUED:
                for v in g.neighbors(u):
                    _promote(v, state, keys, heap)
            state[u] = _NUMBERED
            inverse[u] = len(order)
            order.append(u)
            for v in g.neighbors(u):
                if state[v] == _QUEUED:
                    state[v] = _ACTIVE
                    _promote(v, state, keys, heap)
                    for w in g.neighbors(v):
                        _promote(w, state, keys, heap)
    if len(order) != n:
        raise Error("missing Sloan component")
    return SloanOrder(order^, inverse^)


def sloan_ordering[
    width: Int = 1
](g: SimpleUndirectedGraph) raises -> SloanOrder:
    """Order components by least vertex ID. Empty gives two empty lists.

    Borrow g unchanged. Use pseudo_peripheral_starts and the first
    minimum-degree vertex in each start's farthest BFS layer. Add
    O(1+(V+E)log(V+1)) time and O(1+V) space to the seed search.
    Width is 1, 2, 4, 8 or 16.
    """
    var starts = pseudo_peripheral_starts[width](g)
    var endpoints = List[Tuple[Int, Int]](capacity=len(starts))
    var seen = List[Int](length=g.vertex_count(), fill=0)
    var queue = List[Int](length=g.vertex_count(), fill=0)
    for start in starts:
        var (_, end, _) = _layer_candidate[width](g, start, 1, seen, queue)
        endpoints.append((start, end))
    return sloan_ordering[width](g, ImmSpan(endpoints))
