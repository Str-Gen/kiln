"""Source-labelled shortest paths. See docs/blue1/multi_source_dijkstra.md."""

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


@fieldwise_init
struct MultiSourcePaths(Copyable, Movable):
    """Vertex-indexed distance, source, predecessor and original edge.

    All fields are -1 when unreachable. Roots have both parent fields
    -1. Deep copying costs O(V+1). Keep copies unedited for path lookup.
    """

    var distances: List[Int64]
    var owners: List[Int]
    var parents: List[Int]
    var parent_edges: List[Int]

    @staticmethod
    def _empty(n: Int) -> Self:
        return Self(
            List[Int64](length=n, fill=-1),
            List[Int](length=n, fill=-1),
            List[Int](length=n, fill=-1),
            List[Int](length=n, fill=-1),
        )

    def edge_path_to(self, vertex: Int) raises -> List[Int]:
        """Own original edge IDs in traversal order. Invalid vertices raise.

        Roots and unreachable targets give an empty List. O(1+path length)
        time and space. No references escape.
        """
        var n = len(self.distances)
        if vertex < 0 or vertex >= n:
            raise Error("path target out of bounds")
        if (
            len(self.parents) != n
            or len(self.parent_edges) != n
            or len(self.owners) != n
        ):
            raise Error("inconsistent path labels")
        var path = List[Int]()
        if self.distances[vertex] < 0:
            return path^
        var root = self.owners[vertex]
        var v = vertex
        while v != root:
            if len(path) >= n - 1 or self.parent_edges[v] < 0:
                raise Error("invalid path predecessor")
            path.append(self.parent_edges[v])
            v = self.parents[v]
            if v < 0 or v >= n or self.owners[v] != root:
                raise Error("invalid path owner")
        path.reverse()
        return path^


struct MultiSourceDijkstra[Queue: VertexQueuePolicy = FibonacciDijkstraQueue](
    Movable
):
    """Owned directed graph and reusable search buffers. O(V+E+1) space.

    The Fibonacci queue gives the best search bound. IndexedDijkstraQueue
    selects a binary heap with the same results.
    """

    var _edges: List[WeightedEdge]
    var _offsets: List[Int]
    var _indices: List[Int]
    var _queue: _PolicyQueue[Tuple[Int64, Int], Self.Queue]
    var _ranks: List[Int]
    var _settled: List[Bool]
    var _overflowed: List[Bool]
    var _current: MultiSourcePaths
    var _scratch: MultiSourcePaths

    def __init__(out self, n: Int, edges: List[WeightedEdge]) raises:
        """Copy input in O(V+E+1). Require nonnegative Int64 weights.

        Reject invalid sizes and endpoints. Empty, loops and parallel
        edges are valid. Start with the result for no sources.
        """
        _check_weighted_input[nonnegative=True](n, Span(edges))
        var queue = _PolicyQueue[Tuple[Int64, Int], Self.Queue](n)
        var offsets, indices = _weighted_adjacency(n, Span(edges))
        self._edges = List[WeightedEdge](
            length=len(edges), fill_with=lambda i: edges[i].copy()
        )
        self._offsets = offsets^
        self._indices = indices^
        self._queue = queue^
        self._ranks = List[Int](length=n, fill=-1)
        self._settled = List[Bool](length=n, fill=False)
        self._overflowed = List[Bool](length=n, fill=False)
        self._current = MultiSourcePaths._empty(n)
        self._scratch = MultiSourcePaths._empty(n)

    def result(self) -> ref[self._current] MultiSourcePaths:
        """Borrow in O(1). End the borrow before search, move or destruction."""
        return self._current

    def search(mut self, sources: List[Int]) raises:
        """Minimize distance then first source position. Borrow sources.

        Reject invalid sources or shortest-distance overflow without
        changing the visible answer. Empty reaches nothing. Time
        O(1+len(sources)+E+V log(V+1)) with the default Fibonacci queue,
        O(1+len(sources)+V+(V+E)log(V+1)) with IndexedDijkstraQueue.
        Reuse all working buffers.
        """
        var n = len(self._overflowed)
        for s in sources:
            if s < 0 or s >= n:
                raise Error("source out of bounds")
        ref result = self._scratch
        for v in range(n):
            result.distances[v] = -1
            result.owners[v] = -1
            result.parents[v] = -1
            result.parent_edges[v] = -1
            self._settled[v] = False
            self._overflowed[v] = False
        for rank in range(len(sources)):
            var s = sources[rank]
            if result.distances[s] == -1:
                result.distances[s] = 0
                result.owners[s] = s
                self._ranks[s] = rank
                self._queue.improve(s, (Int64(0), rank))

        while len(self._queue):
            var entry = self._queue.pop_min()
            var u = entry.id
            self._settled[u] = True
            var distance, rank = entry.priority
            for j in range(self._offsets[u], self._offsets[u + 1]):
                var index = self._indices[j]
                ref edge = self._edges[index]
                var v = edge.destination
                if self._settled[v]:
                    continue  # Already settled, even if a zero-cycle returns.
                if distance > Int64.max - edge.weight:
                    self._overflowed[v] = True
                    continue
                var label = (distance + edge.weight, rank)
                if result.distances[v] >= 0 and label >= (
                    result.distances[v],
                    self._ranks[v],
                ):
                    continue
                self._queue.improve(v, label)
                self._ranks[v] = rank
                result.distances[v] = label[0]
                result.owners[v] = sources[rank]
                result.parents[v] = u
                result.parent_edges[v] = index
        # The heap is empty even on numerical failure. A crossing edge
        # may be harmless when another path reaches its target in range.
        for v in range(n):
            if self._overflowed[v] and result.distances[v] < 0:
                raise Error("shortest distance exceeds Int64.max")
        swap(self._scratch, self._current)
