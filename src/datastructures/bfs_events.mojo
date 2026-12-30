"""Breadth-first event order. See docs/bfs-events.md."""
from std.sys import size_of
from .graph import DirectedGraph, _MAX_VERTICES


enum BFSEventKind(Equatable, ImplicitlyCopyable, Writable):
    """Vertex lifecycle, directed edge classes and non-tree target colors."""

    case initialize
    case discover
    case examine_vertex
    case examine_edge
    case tree_edge
    case non_tree_edge
    case gray_target
    case black_target
    case finish

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


@fieldwise_init
struct BFSEvent(ImplicitlyCopyable):
    """Detached O(1) value. Edges use their source's vertex and depth.

    Vertex events have target and row_index -1. Initialize has depth -1.
    Row positions refer to the graph at traversal time.
    """

    var kind: BFSEventKind
    var vertex: Int
    var target: Int
    var row_index: Int
    var depth: Int


def bfs_events[
    G: DirectedGraph
](
    graph: G,
    source: Int,
    visit: Some[def(BFSEvent) raises -> Bool],
    *,
    depth_limit: Int = Int.max,
) raises -> Bool:
    """Deliver independent events until completion (True) or a stop (False).

    Borrow a stable graph. Invalid size or source, including empty, raises
    before callbacks, as does a negative depth limit. Skip boundary rows.
    Graph and visitor errors propagate immediately with
    prior effects intact. O(V+E+1) worst time plus calls, O(V+1) scratch.
    """
    comptime K = BFSEventKind
    var n = graph.vertex_count()
    if n < 0 or n > _MAX_VERTICES or source < 0 or source >= n:
        raise Error("invalid BFS size or source")
    if depth_limit < 0:
        raise Error("negative BFS depth limit")
    for v in range(n):
        if not visit(BFSEvent(K.initialize, v, -1, -1, -1)):
            return False
    # Zero for unseen, depth + 1 for gray, its negation for black.
    var state = List[Int](length=n, fill=0)
    var queue = List[Int](capacity=n)
    state[source] = 1
    if not visit(BFSEvent(K.discover, source, -1, -1, 0)):
        return False
    queue.append(source)
    var head = 0
    while head < len(queue):
        var u = queue[head]
        head += 1
        var depth = state[u] - 1
        if not visit(BFSEvent(K.examine_vertex, u, -1, -1, depth)):
            return False
        var degree = 0 if depth == depth_limit else graph.out_degree(u)
        for i in range(degree):
            var v = graph.neighbor_at(u, i)
            if not visit(BFSEvent(K.examine_edge, u, v, i, depth)):
                return False
            if state[v] == 0:
                if not visit(BFSEvent(K.tree_edge, u, v, i, depth)):
                    return False
                state[v] = depth + 2
                if not visit(BFSEvent(K.discover, v, -1, -1, depth + 1)):
                    return False
                queue.append(v)
            else:
                if not visit(BFSEvent(K.non_tree_edge, u, v, i, depth)):
                    return False
                var kind = K.gray_target if state[v] > 0 else K.black_target
                if not visit(BFSEvent(kind, u, v, i, depth)):
                    return False
        state[u] = -state[u]
        if not visit(BFSEvent(K.finish, u, -1, -1, depth)):
            return False
    return True


def collect_bfs_events[
    G: DirectedGraph
](graph: G, source: Int, *, depth_limit: Int = Int.max) raises -> List[
    BFSEvent
]:
    """Collect ordered vertex and edge events without retaining graph borrows.

    Skip outgoing rows at depth_limit. Negative limits, invalid size or
    source (including empty), oversized output and graph
    errors raise. O(V+E+1) worst-case time and output, O(V+1) scratch.
    """
    var events = List[BFSEvent]()

    def collect(e: BFSEvent) raises {mut events} -> Bool:
        comptime LIMIT = Int.max // size_of[BFSEvent]()
        if len(events) == events.capacity() and len(events) > LIMIT // 2:
            raise Error("BFS event list too large")
        events.append(e)
        return True

    _ = bfs_events(graph, source, collect, depth_limit=depth_limit)
    return events^
