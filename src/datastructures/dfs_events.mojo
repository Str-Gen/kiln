"""Online DFS classification. See docs/blue1/dfs_events.md."""

from .graph import DirectedGraph, _MAX_VERTICES
from .graph_algorithms import _DFSFrame


enum DFSEventKind(Equatable, ImplicitlyCopyable, Writable):
    """Vertex entry and exit, plus exactly one class per directed arc."""

    case discover
    case finish
    case tree_edge
    case back_edge
    case forward_edge
    case cross_edge

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


@fieldwise_init
struct DFSEvent(ImplicitlyCopyable):
    """Independent value. Vertex events have target and row_index -1."""

    var kind: DFSEventKind
    var vertex: Int
    var target: Int
    var row_index: Int


def dfs_events[
    G: DirectedGraph
](graph: G, visit: Some[def(DFSEvent) -> Bool]) raises -> Bool:
    """Visit all vertices and edges of a borrowed stable directed graph.

    Try roots in ascending ID order, follow rows in order. Return False
    immediately on visitor cancellation. Empty is complete. Graph errors
    propagate with earlier events delivered. O(V+E+1) worst-case time
    plus callbacks, O(V+1) scratch, no recursion or retained events.
    """
    comptime K = DFSEventKind
    var n = graph.vertex_count()
    if n < 0 or n > _MAX_VERTICES:
        raise Error("invalid DFS vertex count")
    # Discovery number: zero unseen, positive active, negative finished.
    var time = List[Int](length=n, fill=0)
    var stack = List[_DFSFrame](capacity=n)
    var tick = 0
    for root in range(n):
        if time[root]:
            continue
        tick += 1
        time[root] = tick
        if not visit(DFSEvent(K.discover, root, -1, -1)):
            return False
        stack.append(_DFSFrame(root, 0))
        while len(stack):
            var top = len(stack) - 1
            var u = stack[top].vertex
            var i = stack[top].next_edge
            if i == graph.out_degree(u):
                _ = stack.pop()
                time[u] = -time[u]
                if not visit(DFSEvent(K.finish, u, -1, -1)):
                    return False
                continue
            stack[top].next_edge += 1
            var v = graph.neighbor_at(u, i)
            var kind = K.cross_edge
            if not time[v]:
                kind = K.tree_edge
            elif time[v] > 0:
                kind = K.back_edge
            elif -time[v] > time[u]:
                # Discovered and finished while u was active.
                kind = K.forward_edge
            if not visit(DFSEvent(kind, u, v, i)):
                return False
            if kind == K.tree_edge:
                tick += 1
                time[v] = tick
                if not visit(DFSEvent(K.discover, v, -1, -1)):
                    return False
                stack.append(_DFSFrame(v, 0))
    return True
