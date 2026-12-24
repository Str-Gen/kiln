"""Explicit-start ordering. See docs/blue1/cuthill_mckee.md."""

from .simple_undirected_graph import SimpleUndirectedGraph
from .graph_bandwidth import _vertex_bandwidth


@fieldwise_init
struct CuthillMcKeeOrder(Copyable, Movable):
    """Owned order[position], inverse[vertex] and maximum edge spans.

    An edgeless graph has both bandwidths zero. Independent copies
    take O(V+1) time and storage. Editing the Lists can break inversion.
    """

    var order: List[Int]
    var inverse: List[Int]
    var original_bandwidth: Int
    var bandwidth: Int


def cuthill_mckee(
    g: SimpleUndirectedGraph, starts: List[Int], *, reverse: Bool = False
) raises -> CuthillMcKeeOrder:
    """Borrow a simple graph and exactly one start per component, in order.

    Reject invalid, redundant or missing starts. Empty accepts [].
    Sort each parent's new neighbors by (degree, ID). Optionally
    reverse the entire result. O(1+E+V log(V+1)) worst-case time,
    O(1+V) extra space including results.
    """
    var n = g.vertex_count()
    if len(starts) > n:
        raise Error("too many component starts")
    # Use the output array as a FIFO. Mark at discovery to prevent
    # later parents from claiming a sibling before the sort.
    var order = List[Int](capacity=n)
    var inverse = List[Int](length=n, fill=-1)
    var children = List[Tuple[Int, Int]](capacity=n)
    var head = 0
    var original = 0
    for root in starts:
        if root < 0 or root >= n or inverse[root] >= 0:
            raise Error("invalid or redundant component start")
        order.append(root)
        inverse[root] = 0
        while head < len(order):
            var u = order[head]
            head += 1
            children.clear()
            for v in g.neighbors(u):
                original = max(original, abs(u - v))
                if inverse[v] < 0:
                    inverse[v] = 0
                    children.append((g.degree(v), v))
            if len(children) > 1:
                sort[stable=True](children)
            for child in children:
                order.append(child[1])
    if len(order) != n:
        raise Error("missing component start")
    if reverse:
        order.reverse()
    for i in range(n):
        inverse[order[i]] = i
    var width = 0
    for u in range(n):
        width = max(width, _vertex_bandwidth[1](g, u, inverse))
    return CuthillMcKeeOrder(order^, inverse^, original, width)
