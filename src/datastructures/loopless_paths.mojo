"""Best-first partitions of simple directed paths. See docs/blue1/loopless_paths.md."""

from std.sys import size_of
from .dijkstra_queue import FibonacciDijkstraQueue, VertexQueuePolicy
from .weighted_graph_algorithms import WeightedEdge, _weighted_adjacency
from .bidirectional_dijkstra import WeightedPath, _Front, _validate_pair, _W
from .priority_queue import PriorityQueue


@fieldwise_init
struct _Part(Copyable, Movable):
    var path: WeightedPath
    var fixed: Int
    var banned: List[Int]

    def take(deinit self) -> WeightedPath:
        _ = self.banned^
        return self.path^


def _before(a: _Part, b: _Part) -> Bool:
    if a.path.weight != b.path.weight:
        return a.path.weight < b.path.weight
    ref x = a.path.edge_ids
    ref y = b.path.edge_ids
    for i in range(min(len(x), len(y))):
        if x[i] != y[i]:
            return x[i] < y[i]
    return len(x) < len(y)


def _solve[
    Queue: VertexQueuePolicy
](
    n: Int,
    edges: List[WeightedEdge],
    offsets: List[Int],
    ids: List[Int],
    target: Int,
    prefix: WeightedPath,
    fixed: Int,
    banned: List[Int],
) raises -> Optional[WeightedPath]:
    var start = prefix.vertices[fixed]
    var blocked = List[Bool](length=n, fill=False)
    var excluded = List[Bool](length=len(edges), fill=False)
    var base = _W(0)
    for i in range(fixed):
        blocked[prefix.vertices[i]] = True
        base += _W(edges[prefix.edge_ids[i]].weight)
    for id in banned:
        excluded[id] = True
    var search = _Front[Queue](n, start)
    while len(search.queue):
        var u = search.queue.pop_min().id
        if u == target:
            var tail = List[Int]()
            var v = target
            while v != start:
                var id = search.via[v]
                tail.append(id)
                v = edges[id].source
            var length = fixed + len(tail)
            var result = List[Int](capacity=length)
            var vertices = List[Int](capacity=length + 1)
            result.extend(prefix.edge_ids[:fixed])
            vertices.extend(prefix.vertices[: fixed + 1])
            while len(tail):
                var id = tail.pop()
                result.append(id)
                vertices.append(edges[id].destination)
            return WeightedPath(vertices^, result^, base + search.dist[target])
        for pos in range(offsets[u], offsets[u + 1]):
            var id = ids[pos]
            var v = edges[id].destination
            if blocked[v] or (u == start and excluded[id]):
                continue
            var candidate = search.dist[u] + _W(edges[id].weight)
            if candidate < search.dist[v]:
                search.queue.improve(v, candidate)
                search.dist[v] = candidate
                search.via[v] = id
    return None


def loopless_paths[
    Queue: VertexQueuePolicy = FibonacciDijkstraQueue
](
    n: Int, edges: List[WeightedEdge], source: Int, target: Int, k: Int
) raises -> List[WeightedPath]:
    """Return up to k vertex-simple paths by nondecreasing exact weight.

    Distinguish parallel edges by input ID. Deterministic equal-cost order
    for fixed input. Unreachable or k=0 gives empty. A self query has one
    zero-edge path. Reject bad IDs, negative weights, negative k and
    storage overflow. No borrowed views. Each of at most 1+kV searches takes
    O(E+V log(V+1)) with the default Fibonacci queue. IndexedDijkstraQueue
    selects a binary heap. See docs for output-sensitive bounds.
    """
    _validate_pair(n, edges, source, target)
    if k < 0:
        raise Error("negative path count")
    var result = List[WeightedPath]()
    if not k:
        return result^
    var offsets, ids = _weighted_adjacency(n, Span(edges))
    var initial = WeightedPath([source], [], 0)
    var first = _solve[Queue](n, edges, offsets, ids, target, initial, 0, [])
    if not first:
        return result^
    var queue = PriorityQueue[_Part, _before]()
    queue.push(_Part(first.take(), 0, []))
    while len(queue):
        var part = queue.pop()
        if len(result) + 1 < k:
            # Each remaining path first diverges at exactly one edge.
            for i in range(part.fixed, len(part.path.edge_ids)):
                var banned = List[Int]()
                if i == part.fixed:
                    banned = part.banned.copy()
                banned.append(part.path.edge_ids[i])
                var next = _solve[Queue](
                    n, edges, offsets, ids, target, part.path, i, banned
                )
                if next:
                    if len(queue) >= Int.max // size_of[_Part]() // 2:
                        raise Error("loopless candidate storage overflow")
                    queue.push(_Part(next.take(), i, banned^))
        if len(result) >= Int.max // size_of[WeightedPath]() // 2:
            raise Error("loopless result storage overflow")
        result.append(part^.take())
        if len(result) == k:
            break
    return result^
