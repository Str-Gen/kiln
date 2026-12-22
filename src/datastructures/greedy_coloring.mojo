"""First-fit coloring of a simple graph. See docs/blue1/greedy_coloring.md."""

from .simple_undirected_graph import SimpleUndirectedGraph


@fieldwise_init
struct VertexColoring(Copyable, Movable):
    """Owned color per vertex and distinct count. O(V+1) space and copy."""

    var colors: List[Int]
    var color_count: Int


def greedy_coloring(
    g: SimpleUndirectedGraph, order: List[Int]
) raises -> VertexColoring:
    """Assign the first legal nonnegative color in the borrowed order.

    Require a permutation of all vertices. Empty needs zero colors.
    O(V+E+1) worst-case time with O(V+1) scratch. No input changes.
    """
    var n = g.vertex_count()
    if len(order) != n:
        raise Error("coloring requires every vertex")
    # After validation every mark is -1, ready to reuse for color IDs.
    var mark = List[Int](length=n, fill=-2)
    for u in order:
        if u < 0 or u >= n or mark[u] != -2:
            raise Error("invalid vertex permutation")
        mark[u] = -1

    var colors = List[Int](length=n, fill=-1)
    var count = 0
    for u in order:
        for v in g.neighbors(u):
            var c = colors[v]
            if c >= 0:
                mark[c] = u
        var first = 0
        while first < count and mark[first] == u:
            first += 1
        colors[u] = first
        count = max(count, first + 1)
    return VertexColoring(colors^, count)
