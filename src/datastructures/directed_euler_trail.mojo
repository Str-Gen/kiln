"""Iterative Hierholzer traversal. See docs/blue1/directed_euler_trail.md."""

from .graph import _MAX_VERTICES, _MAX_EDGES


@fieldwise_init
struct EulerTrail(Copyable, Movable):
    """Owned vertices and original directed edge IDs, in traversal order."""

    var vertices: List[Int]
    var edge_ids: List[Int]


def directed_euler_trail(
    n: Int, edges: List[Tuple[Int, Int]], start: Int = -1, end: Int = -1
) raises -> Optional[EulerTrail]:
    """Visit every input edge once. Return None if no such walk exists.

    A required endpoint is a vertex ID, or -1 for unrestricted. Reject
    other IDs and invalid sizes. Borrow edges. With no edges return a
    compatible singleton, or empty lists if n=0. O(1+V+E) time and space.
    """
    var m = len(edges)
    if n < 0 or n > _MAX_VERTICES or m > _MAX_EDGES:
        raise Error("invalid Euler graph size")
    if start < -1 or start >= n or end < -1 or end >= n:
        raise Error("invalid Euler endpoint")
    if not m:
        if start >= 0 and end >= 0 and start != end:
            return None
        var vertices = List[Int]()
        if n:
            vertices.append(max(0, max(start, end)))
        return EulerTrail(vertices^, [])
    var rows = List[List[Int]](capacity=n)
    var balance = List[Int](length=n, fill=0)
    for _ in range(n):
        rows.append(List[Int]())
    for i in range(m):
        var u, v = edges[i]
        if u < 0 or u >= n or v < 0 or v >= n:
            raise Error("invalid Euler arc")
        rows[u].append(i)
        balance[u] += 1
        balance[v] -= 1
    var first = -1
    var last = -1
    for v in range(n):
        if balance[v] == 1 and first < 0:
            first = v
        elif balance[v] == -1 and last < 0:
            last = v
        elif balance[v] != 0:
            return None
    if first < 0:
        first = start if start >= 0 else (end if end >= 0 else edges[0][0])
        last = first
    if (start >= 0 and start != first) or (end >= 0 and end != last):
        return None
    var cursor = List[Int](length=n, fill=0)
    var stack = List[Int](capacity=m + 1)
    var incoming = List[Int](capacity=m)
    var vertices = List[Int](capacity=m + 1)
    var order = List[Int](capacity=m)
    stack.append(first)
    while len(stack):
        var u = stack[len(stack) - 1]
        if cursor[u] < len(rows[u]):
            var id = rows[u][cursor[u]]
            cursor[u] += 1
            stack.append(edges[id][1])
            incoming.append(id)
        else:
            vertices.append(stack.pop())
            if len(incoming):
                order.append(incoming.pop())
    if len(order) != m:
        return None
    vertices.reverse()
    order.reverse()
    return EulerTrail(vertices^, order^)
