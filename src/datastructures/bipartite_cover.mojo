"""Validate and convert a supplied maximum matching. See docs/blue1/bipartite_cover.md."""

from std.sys import size_of
from .bipartite_matching import BipartiteEdge


@fieldwise_init
struct BipartiteCover(Copyable, Movable):
    """Owned ascending partition-local IDs. O(1+cover size) copy."""

    var left: List[Int]
    var right: List[Int]


def bipartite_cover(
    m: Int, n: Int, edges: List[BipartiteEdge], pairs: List[BipartiteEdge]
) raises -> BipartiteCover:
    """Return a minimum vertex cover without recomputing the matching.

    Borrow graph and claimed maximum matching. Allow duplicate graph
    edges and empty partitions. Reject invalid dimensions or endpoints,
    repeated matched vertices, missing edges and augmenting paths.
    O(1+m+n+E) time and space. Empty graph gives an empty cover.
    """
    comptime limit = Int.max // size_of[List[Int]]()
    if m < 0 or n < 0 or m > limit or n > limit or len(pairs) > min(m, n):
        raise Error("invalid cover dimensions")
    var left = List[Int](length=m, fill=-1)
    var right = List[Int](length=n, fill=-1)
    for e in pairs:
        if e.left < 0 or e.left >= m or e.right < 0 or e.right >= n:
            raise Error("invalid matched endpoint")
        if left[e.left] >= 0 or right[e.right] >= 0:
            raise Error("repeated matched vertex")
        left[e.left] = e.right
        right[e.right] = e.left
    var rows = List[List[Int]](capacity=m)
    for _ in range(m):
        rows.append(List[Int]())
    var present = List[Bool](length=m, fill=False)
    for e in edges:
        if e.left < 0 or e.left >= m or e.right < 0 or e.right >= n:
            raise Error("invalid cover endpoint")
        if left[e.left] == e.right:
            present[e.left] = True
        else:
            rows[e.left].append(e.right)
    var seen = List[Bool](length=m, fill=False)
    var reached = List[Bool](length=n, fill=False)
    var todo = List[Int](capacity=m)
    for u in range(m):
        if left[u] < 0:
            seen[u] = True
            todo.append(u)
        elif not present[u]:
            raise Error("matched edge missing from graph")
    while len(todo):
        var u = todo.pop()
        for v in rows[u]:
            if reached[v]:
                continue
            reached[v] = True
            var next = right[v]
            if next < 0:
                raise Error("matching admits an augmenting path")
            if not seen[next]:
                seen[next] = True
                todo.append(next)
    var a = List[Int]()
    var b = List[Int]()
    for u in range(m):
        if not seen[u]:
            a.append(u)
    for v in range(n):
        if reached[v]:
            b.append(v)
    return BipartiteCover(a^, b^)
