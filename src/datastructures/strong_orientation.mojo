"""Strong orientations of undirected multigraphs. See docs/blue1/strong_orientation.md."""

from .undirected_components import UndirectedEdge, _incidence
from .graph_blocks import graph_blocks


@fieldwise_init
struct StrongOrientation(Copyable, Movable):
    """Owned arcs in input order on success. Empty arcs on failure.

    Disconnected inputs give connected=False and bridge_id=-1. For a
    connected input report the first bridge by input ID, or -1 if none.
    """

    var connected: Bool
    var bridge_id: Int
    var arcs: List[Tuple[Int, Int]]

    def success(self) -> Bool:
        """Whether the orientation exists in O(1). A singleton qualifies."""
        return self.connected and self.bridge_id < 0


def strong_orientation(
    n: Int, edges: List[UndirectedEdge]
) raises -> StrongOrientation:
    """Orient every edge so each vertex reaches every other, if possible.

    Borrow a multigraph. Allow parallel edges and loops. Reject invalid
    dimensions or endpoints. Treat zero vertices as disconnected.
    Iterative O(1+V+E) time and space, including bridge verification.
    """
    var rows = _incidence(n, edges)
    if n == 0:
        return StrongOrientation(False, -1, [])
    var arcs = List[Tuple[Int, Int]](length=len(edges), fill=(-1, -1))
    var seen = List[Bool](length=n, fill=False)
    var cursor = List[Int](length=n, fill=0)
    var stack: List[Int] = [0]
    var count = 1
    seen[0] = True
    while len(stack):
        var u = stack[len(stack) - 1]
        if cursor[u] == len(rows[u]):
            _ = stack.pop()
            continue
        var id = rows[u][cursor[u]]
        cursor[u] += 1
        if arcs[id][0] >= 0:
            continue
        var v = edges[id]._other(u)
        arcs[id] = (u, v)
        if not seen[v]:
            seen[v] = True
            count += 1
            stack.append(v)
    if count != n:
        return StrongOrientation(False, -1, [])
    var blocks = graph_blocks(n, edges)
    for i in range(len(edges)):
        if blocks.bridge[i]:
            return StrongOrientation(True, i, [])
    return StrongOrientation(True, -1, arcs^)
