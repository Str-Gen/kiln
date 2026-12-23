"""Minimum undirected disconnecting set. See docs/blue1/edge_connectivity.md."""

from .undirected_components import UndirectedEdge, _incidence
from .graph_blocks import graph_blocks
from .maximum_flow import CapacityEdge, _MAX_FLOW_EDGES
from .push_relabel import push_relabel_max_flow


@fieldwise_init
struct EdgeCut(Copyable, Movable, Sized):
    """Own crossing input IDs in order and the side containing vertex 0.

    For fewer than two vertices mark all vertices and return no edges.
    O(1+V+number of crossing edges) space and independent copy.
    """

    var edge_indices: List[Int]
    var side: List[Bool]

    def __len__(self) -> Int:
        """Edge connectivity, including multiplicities. O(1)."""
        return len(self.edge_indices)


def _component(
    edges: List[UndirectedEdge], rows: List[List[Int]], skip: Int
) -> List[Bool]:
    var marked = List[Bool](length=len(rows), fill=False)
    var todo: List[Int] = [0]
    marked[0] = True
    while todo:
        var u = todo.pop()
        for i in rows[u]:
            if i == skip:
                continue
            var v = edges[i]._other(u)
            if not marked[v]:
                todo.append(v)
                marked[v] = True
    return marked^


def _cut(edges: List[UndirectedEdge], var side: List[Bool]) -> EdgeCut:
    if not side[0]:
        for u in range(len(side)):
            side[u] = not side[u]
    var ids = List[Int]()
    for i in range(len(edges)):
        if side[edges[i].u] != side[edges[i].v]:
            ids.append(i)
    return EdgeCut(ids^, side^)


def edge_connectivity(n: Int, edges: List[UndirectedEdge]) raises -> EdgeCut:
    """Borrow undirected edges and return a minimum global cut.

    Loops never cross. Disconnected graphs and n<2 give zero. Invalid
    sizes and endpoints raise. Worst-case O(1+V+E+V^3 E) time and
    O(V+E+1) space with at most V-1 push–relabel computations.
    """
    var rows = _incidence(n, edges)
    if n < 2:
        return EdgeCut(List[Int](), List[Bool](length=n, fill=True))
    var side = _component(edges, rows, -1)
    for v in range(n):
        if not side[v]:
            return EdgeCut(List[Int](), side^)

    # A minimum nonloop degree gives an upper bound. Count the largest
    # pair multiplicity M in the same scan using a stamp per neighbor.
    var stamp = List[Int](length=n, fill=-1)
    var freq = List[Int](length=n, fill=0)
    var multiplicity = 0
    var best = Int.max
    var root = 0
    var pairs = 0
    for u in range(n):
        var degree = 0
        for i in rows[u]:
            var v = edges[i]._other(u)
            if v == u:
                continue
            degree += 1
            pairs += Int(u < v)
            if stamp[v] != u:
                stamp[v] = u
                freq[v] = 0
            freq[v] += 1
            multiplicity = max(multiplicity, freq[v])
        if degree < best:
            best = degree
            root = u
    side[root] = False
    # A smaller side of size k has at least k*(best-M*(k-1))
    # crossing edges. Avoid the product when testing this bound.
    if best == 1 or best // (n // 2) >= multiplicity:
        return _cut(edges, side^)

    var blocks = graph_blocks(n, edges)
    for i in range(len(edges)):
        if blocks.bridge[i]:
            return _cut(edges, _component(edges, rows, i))
    if best == 2:
        return _cut(edges, side^)

    if pairs > _MAX_FLOW_EDGES // 2:
        raise Error("edge connectivity network exceeds storage")
    var arcs = List[CapacityEdge](capacity=2 * pairs)
    for e in edges:
        if e.u != e.v:
            arcs.append(CapacityEdge(e.u, e.v, 1))
            arcs.append(CapacityEdge(e.v, e.u, 1))
    for target in range(n):
        if target == root:
            continue
        var f = push_relabel_max_flow(n, arcs, root, target)
        if f.value < Int64(best):
            best = Int(f.value)
            side = f.source_side.copy()
            if best == 2:
                break  # Bridge search already rules out a smaller cut.
    return _cut(edges, side^)
