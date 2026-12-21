"""Dense all-pairs shortest paths; CLRS fourth edition §23.2."""

from std.collections import ImmSpan, Span
from std.sys import size_of
from .weighted_graph_algorithms import WeightedEdge, _check_weighted_input


@fieldwise_init
struct FloydWarshallResult(Copyable, Movable):
    """Owned row-major tables, indexed by source * vertex_count + target.

    Copy/storage/destruction O(V²+1), move O(1). If has_negative_cycle,
    all tables are empty. Otherwise unreachable distances are zero, and
    next_vertices/next_edges are -1 for unreachable and diagonal pairs.
    Edge indices refer to original input order. No input references escape.
    Public field edits may break invariants; queries require an unmodified
    result (or a copy preserving the invariants).
    """

    var vertex_count: Int
    var has_negative_cycle: Bool
    var distances: List[Int64]
    var reachable: List[Bool]
    var next_vertices: List[Int]
    var next_edges: List[Int]

    def _index(self, source: Int, target: Int) raises -> Int:
        if source < 0 or source >= self.vertex_count:
            raise Error("Floyd-Warshall source out of range")
        if target < 0 or target >= self.vertex_count:
            raise Error("Floyd-Warshall target out of range")
        if self.has_negative_cycle:
            raise Error("Floyd-Warshall result has a negative cycle")
        return source * self.vertex_count + target

    def distance(self, source: Int, target: Int) raises -> Optional[Int64]:
        """O(1) read-only query; None if unreachable, zero on the diagonal.

        Raise for invalid IDs (including empty graphs) or a negative cycle.
        """
        var index = self._index(source, target)
        if not self.reachable[index]:
            return None
        return self.distances[index]

    def path(self, source: Int, target: Int) raises -> List[Int]:
        """Return owned vertex path; [] if unreachable, [source] if equal.

        O(path length+1) time/space, at most V vertices. Raise for invalid IDs
        or a negative cycle. Read-only; subsequent result edits do not affect
        the returned list. Equal-cost paths retain the first strict optimum.
        """
        var index = self._index(source, target)
        var output = List[Int]()
        if not self.reachable[index]:
            return output^
        output.append(source)
        var current = source
        while current != target:
            current = self.next_vertices[current * self.vertex_count + target]
            output.append(current)
        return output^


def _negative_result(n: Int) -> FloydWarshallResult:
    return FloydWarshallResult(
        n, True, List[Int64](), List[Bool](), List[Int](), List[Int]()
    )


def floyd_warshall(
    vertex_count: Int, edges: List[WeightedEdge]
) raises -> FloydWarshallResult:
    """Borrow a List with the same contract as the span overload."""
    return floyd_warshall(vertex_count, Span(edges))


def floyd_warshall(
    vertex_count: Int, edges: ImmSpan[WeightedEdge, _]
) raises -> FloydWarshallResult:
    """Borrow directed Int64 edges and compute all-pairs shortest paths.

    Validate V, matrix byte/index bounds and every endpoint before allocation.
    Empty graphs succeed. Parallel edges keep the first minimum; loops are
    allowed. A negative cycle anywhere returns a flagged result with empty
    tables, taking precedence over distance overflow. Otherwise raise if any
    exact shortest distance is outside Int64; nonoptimal wide walks are valid.
    Input is unchanged. O(V³+E+1) time, O(V²+1) auxiliary/output space, excluding
    borrowed input. Allocation failure follows stdlib behavior. See the
    contract for the recurrence, arithmetic proof and path tie policy.
    """
    _check_weighted_input(vertex_count, edges)
    comptime Wide = SIMD[DType.int128, 1]
    var n = vertex_count
    if n > 0 and n > (Int.max // size_of[Wide]()) // n:
        raise Error("Floyd-Warshall matrix is too large")
    var count = n * n
    var distances = List[Wide](length=count, fill=0)
    var reachable = List[Bool](length=count, fill=False)
    var next_vertices = List[Int](length=count, fill=-1)
    var next_edges = List[Int](length=count, fill=-1)
    for v in range(n):
        reachable[v * n + v] = True
    for index in range(len(edges)):
        var edge = edges[index].copy()
        if edge.source == edge.destination and edge.weight < 0:
            return _negative_result(n)
        var pair = edge.source * n + edge.destination
        if not reachable[pair] or Wide(edge.weight) < distances[pair]:
            reachable[pair] = True
            distances[pair] = Wide(edge.weight)
            next_vertices[pair] = edge.destination
            next_edges[pair] = index
    for k in range(n):
        for i in range(n):
            var ik = i * n + k
            if not reachable[ik]:
                continue
            for j in range(n):
                var kj = k * n + j
                if not reachable[kj]:
                    continue
                var candidate = distances[ik] + distances[kj]
                # Stop immediately: negative cycles must never amplify sums
                # through later pivots beyond the exact int128 work domain.
                if i == j and candidate < 0:
                    return _negative_result(n)
                var ij = i * n + j
                if not reachable[ij] or candidate < distances[ij]:
                    reachable[ij] = True
                    distances[ij] = candidate
                    next_vertices[ij] = next_vertices[ik]
                    next_edges[ij] = next_edges[ik]
    var output = List[Int64](length=count, fill=0)
    for pair in range(count):
        if reachable[pair]:
            if distances[pair] < Wide(Int64.min) or distances[pair] > Wide(
                Int64.max
            ):
                raise Error("Floyd-Warshall shortest distance is outside Int64")
            output[pair] = Int64(distances[pair])
    return FloydWarshallResult(
        n, False, output^, reachable^, next_vertices^, next_edges^
    )
