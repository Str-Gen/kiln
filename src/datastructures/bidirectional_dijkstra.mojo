"""Two directed Dijkstra frontiers. See docs/blue1/bidirectional_dijkstra.md."""

from std.sys import size_of
from .dijkstra_queue import (
    FibonacciDijkstraQueue,
    VertexQueuePolicy,
    _PolicyQueue,
)
from .weighted_graph_algorithms import (
    WeightedEdge,
    _check_weighted_input,
    _weighted_adjacency,
)
from .graph import CSRGraph
from .graph_transpose import GraphTranspose
from .indexed_priority_queue import PriorityEntry

comptime _W = SIMD[DType.int128, 1]


@fieldwise_init
struct WeightedPath(Copyable, Movable):
    """Own vertices in traversal order, original edge IDs and exact total.

    For a returned path each edge joins the consecutive vertices at its
    position. Copies and storage take O(1+path length).
    """

    var vertices: List[Int]
    var edge_ids: List[Int]
    var weight: _W


def _validate_pair(
    n: Int, edges: List[WeightedEdge], source: Int, target: Int
) raises:
    _check_weighted_input[nonnegative=True](n, Span(edges))
    if source < 0 or source >= n or target < 0 or target >= n:
        raise Error("invalid path endpoint")
    if n > Int.max // size_of[PriorityEntry[_W]]() // 2:
        raise Error("shortest path queue exceeds storage")


struct _Front[Queue: VertexQueuePolicy](Movable):
    var dist: List[_W]
    var via: List[Int]
    var queue: _PolicyQueue[_W, Self.Queue]

    def __init__(out self, n: Int, start: Int) raises:
        self.dist = List[_W](length=n, fill=_W.max)
        self.via = List[Int](length=n, fill=-1)
        self.queue = _PolicyQueue[_W, Self.Queue](n)
        self.dist[start] = 0
        self.queue.improve(start, 0)

    def advance[
        backward: Bool
    ](
        mut self,
        edges: List[WeightedEdge],
        offsets: List[Int],
        ids: List[Int],
        other: Self,
        mut best: _W,
        mut meet: Int,
    ) raises:
        var u = self.queue.pop_min().id
        for j in range(offsets[u], offsets[u + 1]):
            var id = ids[j]
            ref e = edges[id]
            var v = e.source if backward else e.destination
            var candidate = self.dist[u] + _W(e.weight)
            if candidate >= self.dist[v]:
                continue
            # Nonnegative weights preclude a strict decrease after settlement.
            self.queue.improve(v, candidate)
            self.dist[v] = candidate
            self.via[v] = id
            if other.dist[v] != _W.max and candidate + other.dist[v] < best:
                best = candidate + other.dist[v]
                meet = v


def _stitch(
    n: Int,
    edges: List[WeightedEdge],
    front: List[Int],
    back: List[Int],
    meet: Int,
    best: _W,
) -> WeightedPath:
    var vertices = List[Int]()
    var ids = List[Int]()
    var v = meet
    vertices.append(v)
    while front[v] >= 0:
        var id = front[v]
        ids.append(id)
        v = edges[id].source
        vertices.append(v)
    vertices.reverse()
    ids.reverse()
    var position = List[Int](length=n, fill=-1)
    for i in range(len(vertices)):
        position[vertices[i]] = i
    v = meet
    while back[v] >= 0:
        var id = back[v]
        v = edges[id].destination
        if position[v] >= 0:
            # At the optimum any closed portion has cost zero.
            while len(ids) > position[v]:
                position[vertices.pop()] = -1
                _ = ids.pop()
        else:
            ids.append(id)
            position[v] = len(vertices)
            vertices.append(v)
    return WeightedPath(vertices^, ids^, best)


def bidirectional_dijkstra[
    Queue: VertexQueuePolicy = FibonacciDijkstraQueue
](
    n: Int, edges: List[WeightedEdge], source: Int, target: Int
) raises -> Optional[WeightedPath]:
    """Shortest directed path or None if unreachable. Allow zero weights.

    Reject negative weights, invalid endpoints (including empty) and
    oversized storage. Self queries return the zero-edge path. Borrow
    inputs. O(1+E+V log(V+1)) worst time with the default Fibonacci
    queue, O(1+(V+E)log(V+1)) with IndexedDijkstraQueue. O(1+V+E) space.
    """
    _validate_pair(n, edges, source, target)
    if source == target:
        return WeightedPath([source], [], 0)
    var offsets, ids = _weighted_adjacency(n, Span(edges))
    var g = CSRGraph(n, [])
    g._offsets = offsets^
    g._destinations = List[Int](capacity=len(edges))
    for id in ids:
        g._destinations.append(edges[id].destination)
    var transpose = GraphTranspose(g)
    var incoming = List[Int](capacity=len(edges))
    for pos in transpose.positions():
        incoming.append(ids[pos])
    var left = _Front[Queue](n, source)
    var right = _Front[Queue](n, target)
    var best = _W.max
    var meet = -1
    while len(left.queue) and len(right.queue):
        var a = left.queue.min_priority()
        var b = right.queue.min_priority()
        if a + b >= best:
            break
        if a <= b:
            left.advance[False](edges, g._offsets, ids, right, best, meet)
        else:
            right.advance[True](
                edges, transpose.graph()._offsets, incoming, left, best, meet
            )
    if meet < 0:
        return None
    return _stitch(n, edges, left.via, right.via, meet, best)
