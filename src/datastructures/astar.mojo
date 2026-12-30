"""Checked point-to-point shortest paths with consistent heuristics."""

from std.sys import size_of
from .dijkstra_queue import (
    FibonacciDijkstraQueue,
    VertexQueuePolicy,
    _PolicyQueue,
)
from .indexed_priority_queue import PriorityEntry
from .weighted_graph_algorithms import (
    WeightedEdge,
    _check_weighted_input,
    _weighted_adjacency,
)

comptime _Wide = SIMD[DType.int128, 1]


@fieldwise_init
struct AStarResult(Copyable, Movable):
    """Owned path and work counts. Copy O(path length + 1), move O(1).

    None means unreachable, with both lists empty. Otherwise vertices
    include both endpoints and edge_indices refer to the supplied edge
    sequence at call time. Settled includes the goal. Examined edges count
    arcs scanned and relaxations count strict improvements along those arcs.
    """

    var distance: Optional[Int64]
    var vertices: List[Int]
    var edge_indices: List[Int]
    var settled: Int
    var examined_edges: Int
    var relaxations: Int


@fieldwise_init
struct _Priority(Comparable, ImplicitlyCopyable):
    var total: _Wide
    var remaining: Int64

    def __lt__(self, other: Self) -> Bool:
        if self.total != other.total:
            return self.total < other.total
        return self.remaining < other.remaining

    def __eq__(self, other: Self) -> Bool:
        return self.total == other.total and self.remaining == other.remaining


def _check_query(
    n: Int, edges: ImmSpan[WeightedEdge, _], source: Int, goal: Int
) raises:
    _check_weighted_input[nonnegative=True](n, edges)
    if source < 0 or source >= n or goal < 0 or goal >= n:
        raise Error("A* query vertex out of range")
    if n > Int.max // size_of[PriorityEntry[_Priority]]():
        raise Error("A* queue is too large")


def astar[
    Queue: VertexQueuePolicy = FibonacciDijkstraQueue
](
    vertex_count: Int, edges: List[WeightedEdge], source: Int, goal: Int
) raises -> AStarResult:
    """Search with h=0, borrowing a List under the checked span contract."""
    return astar[Queue](vertex_count, Span(edges), source, goal)


def astar[
    Queue: VertexQueuePolicy = FibonacciDijkstraQueue
](
    vertex_count: Int, edges: ImmSpan[WeightedEdge, _], source: Int, goal: Int
) raises -> AStarResult:
    """Search with h=0. Same contract as the heuristic overload."""
    var n = vertex_count
    _check_query(n, edges, source, goal)
    # Zero is consistent for every validated edge.
    var offsets, indices = _weighted_adjacency(n, edges)
    return _search[Queue](
        n, edges, source, goal, List[Int64](length=n, fill=0), offsets, indices
    )


def astar[
    Queue: VertexQueuePolicy = FibonacciDijkstraQueue
](
    vertex_count: Int,
    edges: List[WeightedEdge],
    source: Int,
    goal: Int,
    heuristic: Some[def(Int) -> Int64],
) raises -> AStarResult:
    """Borrow a List with the same contract as the checked span overload."""
    return astar[Queue](vertex_count, Span(edges), source, goal, heuristic)


def astar[
    Queue: VertexQueuePolicy = FibonacciDijkstraQueue
](
    vertex_count: Int,
    edges: ImmSpan[WeightedEdge, _],
    source: Int,
    goal: Int,
    heuristic: Some[def(Int) -> Int64],
) raises -> AStarResult:
    """Search directed arcs, preserving original indices and input order.

    Require nonnegative weights, IDs in [0,V), h >= 0, h(goal) = 0 and
    h(u) <= w + h(v) for every edge. Invoke h once per vertex in ID order
    on valid input. Raise for invalid input (including V=0), size limits,
    or a reachable goal whose optimal distance exceeds Int64.max.
    Borrow without mutation. Return distance zero and one vertex if source
    equals goal. See docs/astar.md for ties and the unreachable result.

    O(E+V log(V+1)) worst case plus V heuristic evaluations, with the
    default Fibonacci queue. IndexedDijkstraQueue selects a binary heap,
    taking O((V+E) log(V+1)). Neither changes the result. O(V) search and
    path space beyond O(V+E) adjacency preparation.
    """
    var n = vertex_count
    _check_query(n, edges, source, goal)
    var h = List[Int64](capacity=n)
    for v in range(n):
        var value = heuristic(v)
        if value < 0 or (v == goal and value != 0):
            raise Error("A* requires nonnegative estimates and zero at goal")
        h.append(value)
    for edge in edges:
        if _Wide(h[edge.source]) > _Wide(edge.weight) + _Wide(
            h[edge.destination]
        ):
            raise Error("inconsistent A* heuristic")
    var offsets, indices = _weighted_adjacency(n, edges)
    return _search[Queue](n, edges, source, goal, h, offsets, indices)


def _search[
    Queue: VertexQueuePolicy
](
    n: Int,
    edges: ImmSpan[WeightedEdge, _],
    source: Int,
    goal: Int,
    h: List[Int64],
    offsets: List[Int],
    indices: List[Int],
) raises -> AStarResult:
    # Consistency makes reduced costs nonnegative. Popped vertices are
    # final and cannot improve again, even across a zero-weight cycle.
    var costs = List[_Wide](length=n, fill=_Wide.max)
    var parent = List[Int](length=n, fill=-1)
    var queue = _PolicyQueue[_Priority, Queue](n)
    var settled = 0
    var examined = 0
    var relaxations = 0
    costs[source] = 0
    queue.improve(source, _Priority(_Wide(h[source]), h[source]))
    while len(queue):
        var u = queue.pop_min().id
        settled += 1
        if u == goal:
            if costs[u] > _Wide(Int64.max):
                raise Error("A* goal distance exceeds Int64.max")
            var path = List[Int]()
            var ids = List[Int]()
            path.append(u)
            while u != source:
                var index = parent[u]
                ids.append(index)
                u = edges[index].source
                path.append(u)
            ids.reverse()
            path.reverse()
            return AStarResult(
                Int64(costs[goal]), path^, ids^, settled, examined, relaxations
            )
        for position in range(offsets[u], offsets[u + 1]):
            examined += 1
            var index = indices[position]
            ref edge = edges[index]
            var v = edge.destination
            # At most V nonnegative Int64 edges plus one estimate fit Wide.
            var candidate = costs[u] + _Wide(edge.weight)
            if candidate < costs[v]:
                costs[v] = candidate
                parent[v] = index
                relaxations += 1
                queue.improve(v, _Priority(candidate + _Wide(h[v]), h[v]))
    return AStarResult(
        None, List[Int](), List[Int](), settled, examined, relaxations
    )
