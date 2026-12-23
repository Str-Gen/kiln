"""Nearest sources by outgoing edge count. See docs/blue1/multi_source_bfs.md."""

from .graph import DirectedGraph, _MAX_VERTICES


@fieldwise_init
struct MultiSourceBFSResult(Copyable, Movable):
    """Owned discovery order and vertex labels. Copy and storage O(V+1).

    A root owns itself with parent -1. An unreachable vertex has all
    labels -1. Keep the public Lists unmodified when using path_to.
    """

    var distances: List[Int]
    var owners: List[Int]
    var parents: List[Int]
    var order: List[Int]

    def path_to(self, vertex: Int) raises -> List[Int]:
        """Own an owner-to-vertex path, empty if unreachable. Invalid ID raises.

        O(1+path length) time and space. No references escape.
        """
        if vertex < 0 or vertex >= len(self.distances):
            raise Error("BFS endpoint out of bounds")
        # Public labels can be edited. Check every index before following
        # a predecessor, including the requested allocation length.
        var n = len(self.distances)
        var distance = self.distances[vertex]
        if distance < -1 or distance >= n or len(self.parents) != n:
            raise Error("inconsistent BFS labels")
        var count = distance + 1
        var path = List[Int](length=count, fill=0)
        var v = vertex
        for j in range(count - 1, -1, -1):
            if v < 0 or v >= n or self.distances[v] != j:
                raise Error("inconsistent BFS parent")
            path[j] = v
            v = self.parents[v]
        return path^


def multi_source_bfs[
    G: DirectedGraph
](graph: G, sources: List[Int]) raises -> MultiSourceBFSResult:
    """Borrow a stable directed graph and a preference-ordered source List.

    Reject invalid sources or size before allocation. An empty source
    list reaches no vertex. Ignore repeats. Minimize outgoing hop count,
    then source order, then discovery order. O(V+E+sources+1) worst-case
    time with O(V+1) result and O(1) scratch under DirectedGraph laws.
    """
    var n = graph.vertex_count()
    if n < 0 or n > _MAX_VERTICES:
        raise Error("invalid vertex count")
    for s in sources:
        if s < 0 or s >= n:
            raise Error("BFS source out of bounds")

    var distances = List[Int](length=n, fill=-1)
    var owners = List[Int](length=n, fill=-1)
    var parents = List[Int](length=n, fill=-1)
    var order = List[Int](capacity=n)
    for s in sources:
        if distances[s] == -1:
            distances[s] = 0
            owners[s] = s
            order.append(s)
    # The unprocessed suffix is the FIFO. Within each layer, blocks
    # occur in source preference order and are extended in row order.
    var head = 0
    while head < len(order):
        var u = order[head]
        head += 1
        for j in range(graph.out_degree(u)):
            var v = graph.neighbor_at(u, j)
            if distances[v] == -1:
                distances[v] = distances[u] + 1
                owners[v] = owners[u]
                parents[v] = u
                order.append(v)
    return MultiSourceBFSResult(distances^, owners^, parents^, order^)
