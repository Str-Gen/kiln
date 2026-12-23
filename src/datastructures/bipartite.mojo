"""Two-coloring or odd-cycle witness. See docs/blue1/bipartite.md."""
from .undirected_components import UndirectedEdge, _incidence


@fieldwise_init
struct BipartiteResult(Copyable, Movable):
    """Owned colors on success, closed odd cycle on failure."""

    var colors: List[Int]
    var odd_cycle: List[Int]


def _cycle(var u: Int, var v: Int, parent: List[Int]) -> List[Int]:
    # Same-color endpoints of a BFS edge have the same depth.
    var start = u
    var path = List[Int]()
    var tail = List[Int]()
    while u != v:
        path.append(u)
        tail.append(v)
        u = parent[u]
        v = parent[v]
    path.append(u)
    while len(tail):
        path.append(tail.pop())
    path.append(start)
    return path^


def bipartite(n: Int, edges: List[UndirectedEdge]) raises -> BipartiteResult:
    """Validate all edges and run BFS on every component. O(V+E+1)."""
    var adj = _incidence(n, edges)
    var colors = List[Int](length=n, fill=-1)
    var parent = List[Int](length=n, fill=-1)
    var q = List[Int]()
    var head = 0
    for root in range(n):
        if colors[root] >= 0:
            continue
        colors[root] = 0
        q.append(root)
        while head < len(q):
            var u = q[head]
            head += 1
            for i in adj[u]:
                var v = edges[i]._other(u)
                if colors[v] < 0:
                    colors[v] = 1 - colors[u]
                    parent[v] = u
                    q.append(v)
                elif colors[v] == colors[u]:
                    return BipartiteResult(List[Int](), _cycle(u, v, parent))
    return BipartiteResult(colors^, List[Int]())
