from std.collections import Span
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    WeightedEdge,
    DijkstraQueue,
    IndexedDijkstraQueue,
    FibonacciDijkstraQueue,
    VertexQueue,
    IndexedVertexQueue,
    FibonacciVertexQueue,
    PriorityEntry,
    dijkstra,
)


struct _Scan(DijkstraQueue):
    """External queue selecting the next minimum by a dense scan."""

    var values: List[Int64]
    var count: Int

    def __init__(out self, vertices: Int) raises:
        self.values = List[Int64](length=vertices, fill=-1)
        self.count = 0

    def __len__(self) -> Int:
        return self.count

    def improve(mut self, vertex: Int, distance: Int64) raises:
        if self.values[vertex] == -1:
            self.count += 1
        elif self.values[vertex] <= distance:
            raise Error("not a strict improvement")
        self.values[vertex] = distance

    def pop_min(mut self) raises -> PriorityEntry[Int64]:
        var best = -1
        for i in range(len(self.values)):
            if self.values[i] != -1 and (
                best == -1 or self.values[i] < self.values[best]
            ):
                best = i
        if best == -1:
            raise Error("empty scan")
        var result = PriorityEntry[Int64](best, self.values[best])
        self.values[best] = -1
        self.count -= 1
        return result^


def _check[Q: DijkstraQueue]() raises:
    for size in [-1, Int.max]:
        with assert_raises():
            _ = Q(size)
    var q = Q(5)
    with assert_raises():
        _ = q.pop_min()
    for v in [-1, 5]:
        with assert_raises():
            q.improve(v, 0)
    q.improve(4, Int64.max)
    q.improve(3, 8)
    q.improve(2, 12)
    q.improve(2, 8)
    for worse in [-1, 8, 9]:
        with assert_raises():
            q.improve(2, Int64(worse))
    assert_equal(len(q), 3)
    assert_equal(q.pop_min().id, 2)
    q.improve(2, 6)
    assert_equal(q.pop_min().id, 2)
    assert_equal(q.pop_min().id, 3)
    assert_equal(q.pop_min().priority, Int64.max)
    assert_equal(len(q), 0)


def test_addressable_priorities() raises:
    _check[IndexedDijkstraQueue]()
    _check[FibonacciDijkstraQueue]()
    var none = List[WeightedEdge]()
    with assert_raises():
        _ = dijkstra[FibonacciDijkstraQueue](Int.max // 64, none, 0)


def _same(n: Int, edges: List[WeightedEdge], source: Int) raises:
    var default_result = dijkstra(n, edges, source)
    var indexed = dijkstra[IndexedDijkstraQueue](n, edges, source)
    assert_equal(indexed.distances, default_result.distances)
    assert_equal(indexed.parents, default_result.parents)
    assert_equal(indexed.parent_edges, default_result.parent_edges)
    var fibonacci = dijkstra[FibonacciDijkstraQueue](n, Span(edges), source)
    var scan = dijkstra[_Scan](n, edges, source)
    assert_equal(fibonacci.distances, default_result.distances)
    assert_equal(fibonacci.parents, default_result.parents)
    assert_equal(fibonacci.parent_edges, default_result.parent_edges)
    assert_equal(scan.distances, default_result.distances)
    assert_equal(scan.parent_edges, default_result.parent_edges)


def test_all_simple_paths_three_vertices() raises:
    # Each non-loop arc is absent, free, or costs 1 or 2. Every
    # shortest simple path has at most one intermediate vertex.
    for state in range(4096):
        var edges = List[WeightedEdge]()
        var cost = List[Int64](length=9, fill=100)
        var code = state
        for a in range(3):
            for b in range(3):
                if a == b:
                    cost[3 * a + b] = 0
                    continue
                var w = Int64((code & 3) - 1)
                code >>= 2
                if w >= 0:
                    edges.append(WeightedEdge(a, b, w))
                    cost[3 * a + b] = w
        for source in range(3):
            _same(3, edges, source)
            var found = dijkstra[FibonacciDijkstraQueue](3, edges, source)
            for dst in range(3):
                var best = cost[3 * source + dst]
                for via in range(3):
                    best = min(
                        best, cost[3 * source + via] + cost[3 * via + dst]
                    )
                assert_equal(
                    found.distances[dst], Int64(-1) if best == 100 else best
                )


def test_repeated_relaxation_and_tie_breaks() raises:
    var edges = List[WeightedEdge]()
    for i in range(64):
        edges.append(WeightedEdge(i, i, 0))
        for j in range(i + 1, 64):
            edges.append(WeightedEdge(i, j, Int64(250 - i * 2)))
        edges.append(WeightedEdge(i, i + 1, 1))
        edges.append(WeightedEdge(i, i + 1, 1))
    _same(66, edges, 0)
    var result = dijkstra[FibonacciDijkstraQueue](66, edges, 0)
    assert_equal(result.distances[64], 64)
    assert_equal(result.distances[65], -1)
    var ties: List[WeightedEdge] = [
        WeightedEdge(0, 2, 1),
        WeightedEdge(0, 1, 1),
        WeightedEdge(2, 3, 1),
        WeightedEdge(1, 3, 1),
        WeightedEdge(1, 3, 1),
    ]
    _same(4, ties, 0)
    assert_equal(
        dijkstra[FibonacciDijkstraQueue](4, ties, 0).parent_edges[3], 3
    )


def test_validation_and_nonoptimal_overflow() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, Int64.max),
        WeightedEdge(1, 2, 1),
    ]
    with assert_raises():
        _ = dijkstra[FibonacciDijkstraQueue](3, edges, 0)
    edges.append(WeightedEdge(0, 2, Int64.max))
    _same(3, edges, 0)
    for bad in [
        WeightedEdge(2, 2, -1),
        WeightedEdge(3, 2, 0),
        WeightedEdge(0, -1, 0),
    ]:
        var inputs: List[WeightedEdge] = [bad.copy()]
        with assert_raises():
            _ = dijkstra[FibonacciDijkstraQueue](3, inputs, 0)
    with assert_raises():
        _ = dijkstra[FibonacciDijkstraQueue](3, edges, 3)


def _model[
    Q: VertexQueue, n: Int
](mut queue: Q, convert: def(Int) thin -> Q.Priority) raises:
    # Mixed insertions, decreases and removals against a dense scan. Two
    # drains per queue also cover storage reuse.
    var state = UInt64(n)
    for _ in range(2):
        var keys = List[Int](length=n, fill=Int.max)
        var live = 0
        for step in range(40 * n):
            state = state * 6364136223846793005 + 1442695040888963407
            var v = Int((state >> 33) % UInt64(n))
            if live and (state >> 60 < 5 or step >= 38 * n):
                var best = 0
                for i in range(1, n):
                    if keys[i] < keys[best]:
                        best = i
                assert_equal(queue.pop_min().id, best)
                keys[best] = Int.max
                live -= 1
            elif step < 38 * n:
                var fresh = keys[v] == Int.max
                var key = Int((state >> 20) % 64) - 32
                if not fresh:
                    key = keys[v] - 1 - Int((state >> 20) % 8)
                    with assert_raises():
                        queue.improve(v, convert(keys[v]))
                queue.improve(v, convert(key))
                keys[v] = key
                live += Int(fresh)
            assert_equal(len(queue), live)
        while live:
            _ = queue.pop_min()
            live -= 1
        with assert_raises():
            _ = queue.min_priority()


def _signed(x: Int) -> Int64:
    return Int64(x)


def _pair(x: Int) -> Tuple[Int64, Int]:
    # Floor division keeps the lexicographic order equal to the key order.
    return (Int64(x // 4), x - x // 4 * 4)


def test_signed_and_tuple_priorities() raises:
    var a = IndexedVertexQueue[Int64](33)
    _model[n=33](a, _signed)
    var b = FibonacciVertexQueue[Int64](33)
    _model[n=33](b, _signed)
    var c = IndexedVertexQueue[Tuple[Int64, Int]](33)
    _model[n=33](c, _pair)
    var d = FibonacciVertexQueue[Tuple[Int64, Int]](33)
    _model[n=33](d, _pair)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
