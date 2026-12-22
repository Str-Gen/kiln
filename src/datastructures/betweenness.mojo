"""Undirected Brandes scores. See docs/blue1/betweenness.md."""
from .undirected_components import UndirectedEdge, _incidence


def betweenness(
    n: Int, edges: List[UndirectedEdge], normalized: Bool = False
) raises -> List[Float64]:
    """Own internal-vertex scores for unordered pairs. Empty works.

    Divide by choose(n-1,2) if normalized and n>2. Same validation,
    overflow behavior and time and space bounds as edge_betweenness.
    """
    return _brandes[False](n, edges, normalized)


def edge_betweenness(
    n: Int, edges: List[UndirectedEdge], normalized: Bool = False
) raises -> List[Float64]:
    """Own one score per original edge. Borrow unweighted undirected input.

    Count unordered pairs, separating parallel paths. Loops score zero.
    Divide by choose(n,2) if normalized and n>1. No edges gives [].
    Invalid sizes or endpoints and UInt64 path count overflow raise.
    O(1+V*(V+E)) worst-case time, O(1+V+E) space including result.
    """
    return _brandes[True](n, edges, normalized)


def _brandes[
    by_edge: Bool
](n: Int, edges: List[UndirectedEdge], normalized: Bool) raises -> List[
    Float64
]:
    var adj = _incidence(n, edges)
    var score = List[Float64](length=len(edges) if by_edge else n, fill=0)
    var queue = List[Int](capacity=n)
    var dist = List[Int](length=n, fill=-1)
    var paths = List[UInt64](length=n, fill=0)
    var dep = List[Float64](length=n, fill=0)
    for s in range(n):
        if not adj[s]:
            continue
        queue.clear()
        queue.append(s)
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
        for pos in range(len(queue) - 1, 0, -1):
            var v = queue[pos]
            comptime if not by_edge:
                score[v] += dep[v]
            for i in adj[v]:
                var u = edges[i]._other(v)
                if dist[u] + 1 == dist[v]:
                    var credit = (
                        Float64(paths[u]) / Float64(paths[v]) * (1 + dep[v])
                    )
                    dep[u] += credit
                    comptime if by_edge:
                        score[i] += credit
        # Reset only the visited component. Every nonzero path count
        # and dependency belongs to a vertex in the discovery queue.
        for v in queue:
            dist[v] = -1
            paths[v] = 0
            dep[v] = 0
    var scale = Float64(0.5)
    var size = n if by_edge else n - 1
    if normalized and size > 1:
        scale = 1.0 / (Float64(size) * Float64(size - 1))
    for i in range(len(score)):
        score[i] *= scale
    return score^
