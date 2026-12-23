"""Degree-oriented triangle intersections. See docs/blue1/triangle_counts.md."""

from .simple_undirected_graph import SimpleUndirectedGraph

comptime _Count = SIMD[DType.uint128, 1]


@fieldwise_init
struct TriangleCounts(Copyable, Movable):
    """Owned counts by vertex, global triangles and tested directed two-step walks.
    """

    var per_vertex: List[Int]
    var total: _Count
    var probes: _Count


def triangle_counts(g: SimpleUndirectedGraph) raises -> TriangleCounts:
    """Count each undirected triangle once and once per incident vertex.

    Borrow the graph. Empty gives zero and an empty List. O(1+V+E√E)
    worst time and O(1+V+E) peak storage. Exact unsigned 128-bit totals.
    """
    var n = g.vertex_count()
    var forward = List[List[Int]](capacity=n)
    for u in range(n):
        var row = List[Int]()
        var du = g.degree(u)
        for v in g.neighbors(u):
            var dv = g.degree(v)
            if du < dv or (du == dv and u < v):
                row.append(v)
        forward.append(row^)
    var mark = List[Int](length=n, fill=-1)
    var counts = List[Int](length=n, fill=0)
    var total = _Count(0)
    var probes = _Count(0)
    for u in range(n):
        for v in forward[u]:
            mark[v] = u
        for v in forward[u]:
            probes += _Count(len(forward[v]))
            for w in forward[v]:
                if mark[w] == u:
                    counts[u] += 1
                    counts[v] += 1
                    counts[w] += 1
                    total += 1
    return TriangleCounts(counts^, total, probes)
