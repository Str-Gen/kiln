"""Undirected Brandes scores. See docs/blue1/betweenness.md."""
from .undirected_components import UndirectedEdge, _incidence


def betweenness(
    n: Int, edges: List[UndirectedEdge], normalized: Bool = False
) raises -> List[Float64]:
    var adj = _incidence(n, edges)
    var score = List[Float64](length=n, fill=0)
    for s in range(n):
        var queue: List[Int] = [s]
        var dist = List[Int](length=n, fill=-1)
        var paths = List[UInt64](length=n, fill=0)
        dist[s] = 0
        paths[s] = 1
        var head = 0
        while head < len(queue):
            var u = queue[head]
            head += 1
            for i in adj[u]:
                var v = edges[i]._other(u)
                if dist[v] < 0:
                    dist[v] = dist[u] + 1
                    queue.append(v)
                if dist[v] == dist[u] + 1:
                    if paths[v] > UInt64.max - paths[u]:
                        raise Error("path count overflow")
                    paths[v] += paths[u]
        var dep = List[Float64](length=n, fill=0)
        while len(queue) > 1:
            var v = queue.pop()
            score[v] += dep[v]
            for i in adj[v]:
                var u = edges[i]._other(v)
                if dist[u] + 1 == dist[v]:
                    dep[u] += (
                        Float64(paths[u]) / Float64(paths[v]) * (1 + dep[v])
                    )
    var scale = Float64(0.5)
    if normalized and n > 2:
        scale = 1.0 / (Float64(n - 1) * Float64(n - 2))
    for i in range(n):
        score[i] *= scale
    return score^
