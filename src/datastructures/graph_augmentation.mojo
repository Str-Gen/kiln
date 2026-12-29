"""Undirected graph augmentation. See docs/graph-augmentation.md."""

from ._left_right import _Rotation, _rows
from .graph import _MAX_EDGES
from .graph_blocks import graph_blocks
from .planarity import _face_successors
from .undirected_components import UndirectedEdge, connected_components


def connecting_edges(
    n: Int, edges: List[UndirectedEdge]
) raises -> List[UndirectedEdge]:
    """Return a minimum set of edges connecting the components.

    Order components by minimum vertex. Join the greatest vertex of each
    to the least of the next. Empty and connected graphs need no edges.
    Loops and parallel edges are valid. Borrows the graph without edits.
    Takes O(1 + V + E) time and space, including O(1 + components) output.

    Raises:
        Error: Invalid graph size or endpoint outside [0, n).
    """
    var labels = connected_components(n, edges)
    var links = List[UndirectedEdge]()
    for v in range(n):
        # Labels first appear consecutively, starting with zero.
        if labels[v] > len(links):
            links.append(UndirectedEdge(0, v))
    if len(links):
        for u in range(n):
            var group = labels[u]
            if group < len(links):
                links[group].u = u
    return links^


@fieldwise_init
struct PlanarAugmentation(Copyable, Movable):
    """Own a graph and sphere embedding. Copy in O(1 + V + E) time and space."""

    var edges: List[UndirectedEdge]
    """Input edges followed by bypass edges in insertion order."""

    var rotation: List[List[Int]]
    """Cyclic outgoing dart IDs for the complete edge list."""


def _insert_after(mut order: _Rotation, previous: Int):
    var dart = len(order.prev)
    order.prev.append(-1)
    order.following.append(-1)
    order._after(previous, dart)


def augment_biconnected_planar(
    n: Int, edges: List[UndirectedEdge], rotation: List[List[Int]]
) raises -> PlanarAugmentation:
    """Bypass all articulation points in a connected sphere embedding.

    Borrow the inputs. Return the original edges and additions with updated
    dart rows. Keep original nonloop order. At cuts move loops to the row
    end in edge order. One and two vertices require no augmentation.
    Work and storage are O(1 + V + E), including validation and output.

    Raises:
        Error: Invalid size, endpoint or rotation, empty or disconnected
            graph, or too many output edges.
    """
    if _face_successors(n, edges, rotation)[0] != 1:
        raise Error("expected a connected planar embedding")

    var blocks = graph_blocks(n, edges)
    var order = _Rotation(n, len(edges))
    for v in range(n):
        for d in rotation[v]:
            if blocks.articulation[v] and edges[d // 2]._other(v) == v:
                continue
            order._append(v, d)

    # A new edge can have different original block IDs at its two ends.
    var local = List[Int](capacity=2 * len(edges))
    for group in blocks.block:
        local.append(group)
        local.append(group)
    var seen = List[Int](length=len(edges), fill=-1)
    var augmented = edges.copy()
    for v in range(n):
        if not blocks.articulation[v]:
            continue
        var first = order.first[v]
        seen[local[first]] = v
        var right = order.following[first]
        while right != first:
            var group = local[right]
            if seen[group] != v:
                seen[group] = v
                if len(augmented) >= _MAX_EDGES // 2:
                    raise Error("too many augmented edges")
                var left = order.prev[right]
                var a = augmented[left // 2]._other(v)
                var b = augmented[right // 2]._other(v)
                augmented.append(UndirectedEdge(a, b))
                # Cut a triangle off the current face at a -> v -> b.
                var before = order.prev[left ^ 1]
                _insert_after(order, before)
                _insert_after(order, right ^ 1)
                local.append(local[left ^ 1])
                local.append(local[right ^ 1])
            right = order.following[right]

    var rows = _rows(n)
    for v in range(n):
        var d = order.first[v]
        while d >= 0:
            rows[v].append(d)
            d = order.following[d]
            if d == order.first[v]:
                break
    for i in range(len(edges)):
        var v = edges[i].u
        if edges[i].v == v and blocks.articulation[v]:
            rows[v].append(2 * i)
            rows[v].append(2 * i + 1)
    return PlanarAugmentation(augmented^, rows^)
