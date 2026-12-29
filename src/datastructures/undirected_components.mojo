"""Undirected multigraph traversal. See docs/blue1/undirected_components.md."""
from .graph import _MAX_VERTICES, _MAX_EDGES


@fieldwise_init
struct UndirectedEdge(Copyable, Movable):
    """One undirected edge. Input position identifies parallel copies."""

    var u: Int
    var v: Int

    def _other(self, x: Int) -> Int:
        return self.v if x == self.u else self.u


def _incidence(n: Int, edges: List[UndirectedEdge]) raises -> List[List[Int]]:
    if n < 0 or n > _MAX_VERTICES or len(edges) > _MAX_EDGES // 2:
        raise Error("invalid graph size")
    for e in edges:
        if e.u < 0 or e.u >= n or e.v < 0 or e.v >= n:
            raise Error("endpoint out of bounds")
    var rows = List[List[Int]](capacity=n)
    for _ in range(n):
        rows.append(List[Int]())
    for i in range(len(edges)):
        rows[edges[i].u].append(i)
        rows[edges[i].v].append(i)
    return rows^


def connected_components(
    n: Int, edges: List[UndirectedEdge]
) raises -> List[Int]:
    """Label components by first vertex in O(V+E+1) time and space."""
    return _component_labels(edges, _incidence(n, edges))


def _component_labels(
    edges: List[UndirectedEdge], adj: List[List[Int]]
) -> List[Int]:
    var n = len(adj)
    var label = List[Int](length=n, fill=-1)
    var todo = List[Int]()
    var count = 0
    for root in range(n):
        if label[root] >= 0:
            continue
        label[root] = count
        todo.append(root)
        while len(todo):
            var u = todo.pop()
            for i in adj[u]:
                var v = edges[i]._other(u)
                if label[v] < 0:
                    label[v] = count
                    todo.append(v)
        count += 1
    return label^
