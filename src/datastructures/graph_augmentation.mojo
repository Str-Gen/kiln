"""Undirected graph augmentation. See docs/graph-augmentation.md."""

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
