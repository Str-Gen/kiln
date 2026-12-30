"""Exhaustive simple paths, Dijkstra and a separate stdlib heap frontier."""

from std.collections.binary_heap import BinaryHeap
from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)
from datastructures import (
    AStarResult,
    WeightedEdge,
    astar,
    dijkstra,
    IndexedDijkstraQueue,
)

comptime Wide = SIMD[DType.int128, 1]


def verify(
    result: AStarResult,
    n: Int,
    edges: List[WeightedEdge],
    source: Int,
    goal: Int,
    expected: Int64,
) raises:
    assert_true(1 <= result.settled and result.settled <= n)
    assert_true(result.relaxations <= result.examined_edges)
    assert_true(result.examined_edges <= len(edges))
    if expected == -1:
        assert_false(Bool(result.distance))
        assert_equal(len(result.vertices), 0)
        assert_equal(len(result.edge_indices), 0)
        return
    assert_true(Bool(result.distance))
    assert_equal(result.distance.value(), expected)
    assert_equal(len(result.vertices), len(result.edge_indices) + 1)
    assert_equal(result.vertices[0], source)
    assert_equal(result.vertices[len(result.vertices) - 1], goal)
    var seen = List[Bool](length=n, fill=False)
    var total = Wide(0)
    for i in range(len(result.vertices)):
        var v = result.vertices[i]
        assert_true(0 <= v and v < n)
        assert_false(seen[v])
        seen[v] = True
        if i:
            var id = result.edge_indices[i - 1]
            assert_true(0 <= id and id < len(edges))
            assert_equal(edges[id].source, result.vertices[i - 1])
            assert_equal(edges[id].destination, v)
            total += Wide(edges[id].weight)
    assert_true(total == Wide(expected))


def enumerate_paths(
    edges: List[WeightedEdge], u: Int, goal: Int, mut used: List[Bool]
) -> Int64:
    # Enumerate every simple path. Test weights and graph sizes are tiny.
    if u == goal:
        return 0
    used[u] = True
    var best = Int64(-1)
    for e in edges:
        if e.source == u and not used[e.destination]:
            var tail = enumerate_paths(edges, e.destination, goal, used)
            if tail != -1 and (best == -1 or tail + e.weight < best):
                best = tail + e.weight
    used[u] = False
    return best


def test_all_ternary_three_vertex_graphs() raises:
    for code in range(729):
        var edges = List[WeightedEdge]()
        var digits = code
        for u in range(3):
            for v in range(3):
                if u != v:
                    var state = digits % 3
                    digits //= 3
                    if state:
                        edges.append(WeightedEdge(u, v, Int64(2 * (state - 1))))
        for source in range(3):
            for goal in range(3):
                var used = List[Bool](length=3, fill=False)
                var expected = enumerate_paths(edges, source, goal, used)
                verify(
                    astar(3, edges, source, goal),
                    3,
                    edges,
                    source,
                    goal,
                    expected,
                )


@fieldwise_init
struct Label(Comparable, Copyable, Movable):
    var id: Int
    var cost: Int64
    var estimate: Int64

    def __lt__(self, other: Self) -> Bool:
        # Reverse the priority for stdlib BinaryHeap's maximum.
        var f = self.cost + self.estimate
        var g = other.cost + other.estimate
        if f != g:
            return f > g
        if self.estimate != other.estimate:
            return self.estimate > other.estimate
        return self.id > other.id

    def __eq__(self, other: Self) -> Bool:
        return (
            self.id == other.id
            and self.cost == other.cost
            and self.estimate == other.estimate
        )


def compare_heap(
    result: AStarResult,
    edges: List[WeightedEdge],
    source: Int,
    goal: Int,
    h: List[Int64],
) raises:
    # No decrease-key in BinaryHeap. Insert a fresh label and skip stale
    # copies on extraction. Only the small-weight generated cases use this.
    var heap = BinaryHeap[Label]()
    var best = List[Int64](length=len(h), fill=-1)
    best[source] = 0
    heap.push(Label(source, 0, h[source]))
    var pops = 0
    var examined = 0
    var improvements = 0
    while len(heap):
        var label = heap.pop()
        if label.cost != best[label.id]:
            continue
        pops += 1
        if label.id == goal:
            break
        for e in edges:
            if e.source == label.id:
                examined += 1
                var v = e.destination
                var candidate = label.cost + e.weight
                if best[v] == -1 or candidate < best[v]:
                    best[v] = candidate
                    improvements += 1
                    heap.push(Label(v, candidate, h[v]))
    assert_equal(result.settled, pops)
    assert_equal(result.examined_edges, examined)
    assert_equal(result.relaxations, improvements)
    if best[goal] >= 0:
        assert_equal(result.distance.value(), best[goal])
    else:
        assert_false(Bool(result.distance))


def test_consistent_heuristics_and_dijkstra() raises:
    var s = UInt64(20261221)
    for sample in range(140):
        var n = 7 + sample % 53
        var edges = List[WeightedEdge]()
        for _ in range((sample % 9) * n):
            s = s * 6364136223846793005 + 1442695040888963407
            var u = Int(s % UInt64(n))
            var v = Int((s >> 16) % UInt64(n))
            # Absolute displacement is a lower bound in these cost units.
            edges.append(
                WeightedEdge(u, v, Int64(abs(u - v) + Int((s >> 32) % 6)))
            )
        var source = (sample * 17) % n
        var goal = (sample * 31 + 1) % n
        var h = List[Int64]()
        for v in range(n):
            h.append(Int64(abs(v - goal)))

        def estimate(v: Int) {imm h} -> Int64:
            return h[v]

        var expected = dijkstra(n, edges, source).distances[goal]
        var result = astar(n, edges, source, goal, estimate)
        verify(result, n, edges, source, goal, expected)
        compare_heap(result, edges, source, goal, h)
        var zero = astar(n, edges, source, goal)
        verify(zero, n, edges, source, goal, expected)
        compare_heap(zero, edges, source, goal, List[Int64](length=n, fill=0))


def test_parallel_edges_zero_cycles_subspan_and_ownership() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(-1, 20, -7),
        WeightedEdge(0, 1, 7),
        WeightedEdge(0, 1, 0),
        WeightedEdge(0, 1, 0),
        WeightedEdge(1, 0, 0),
        WeightedEdge(1, 1, 0),
        WeightedEdge(1, 2, 0),
        WeightedEdge(2, 1, 0),
        WeightedEdge(2, 3, 5),
        WeightedEdge(4, 4, -1),
    ]
    var route = astar(4, edges[1:9], 0, 3)
    assert_equal(route.distance.value(), 5)
    assert_equal(route.vertices, [0, 1, 2, 3])
    assert_equal(route.edge_indices, [1, 5, 7])
    assert_equal(route.settled, 4)
    assert_equal(route.examined_edges, 8)
    assert_equal(route.relaxations, 4)
    var copy = route.copy()
    route.vertices[0] = 42
    edges.clear()
    assert_equal(copy.vertices, [0, 1, 2, 3])
    assert_equal(copy.edge_indices, [1, 5, 7])
    var none = astar(4, edges, 1, 3)
    verify(none, 4, edges, 1, 3, -1)
    var trivial = astar(4, edges, 1, 1)
    verify(trivial, 4, edges, 1, 1, 0)
    assert_equal(trivial.settled, 1)
    assert_equal(trivial.examined_edges, 0)


def test_ties_and_callback_count() raises:
    var edges = List[WeightedEdge]()
    for v in range(1, 64):
        edges.append(WeightedEdge(0, v, 1))
        edges.append(WeightedEdge(v, 64, 1))
    var calls = ArcPointer(List[Int]())

    def estimate(v: Int) {imm calls} -> Int64:
        calls[].append(v)
        return Int64(2 if v == 0 else (0 if v == 64 else 1))

    var guided = astar(65, edges[:], 0, 64, estimate)
    var zero = astar(65, edges, 0, 64)
    assert_equal(len(calls[]), 65)
    for i in range(65):
        assert_equal(calls[][i], i)
    assert_equal(guided.settled, 3)
    assert_equal(guided.examined_edges, 64)
    assert_equal(guided.vertices, [0, 1, 64])
    assert_equal(zero.settled, 65)
    assert_equal(zero.distance.value(), guided.distance.value())


def test_overflow_is_goal_specific() raises:
    var m = Int64.max
    var edges: List[WeightedEdge] = [
        WeightedEdge(0, 1, 1),
        WeightedEdge(1, 2, m),
        WeightedEdge(2, 3, m),
        WeightedEdge(3, 4, m),
    ]
    verify(astar(6, edges, 0, 5), 6, edges, 0, 5, -1)
    with assert_raises():
        _ = astar(6, edges, 0, 2)
    with assert_raises():
        _ = astar(6, edges, 0, 4)
    edges.append(WeightedEdge(0, 2, m))
    verify(astar(6, edges, 0, 2), 6, edges, 0, 2, m)
    edges.append(WeightedEdge(0, 4, m))

    def estimate(v: Int) -> Int64:
        return Int64(0) if v == 4 else Int64.max

    # Both g+h and w+h can exceed Int64.max. The direct goal is valid.
    verify(astar(6, edges, 0, 4, estimate), 6, edges, 0, 4, m)
    edges.append(WeightedEdge(0, 5, 7))
    verify(astar(6, edges, 0, 5), 6, edges, 0, 5, 7)


def test_invalid_inputs_even_off_route() raises:
    var edges = List[WeightedEdge]()
    for n in [-1, 0, Int.max]:
        with assert_raises():
            _ = astar(n, edges, 0, 0)
    for i in [-1, 3]:
        with assert_raises():
            _ = astar(3, edges, i, 1)
        with assert_raises():
            _ = astar(3, edges, 1, i)
        with assert_raises():
            _ = astar(3, [WeightedEdge(1, i, 0)], 0, 0)
        with assert_raises():
            _ = astar(3, [WeightedEdge(i, 1, 0)], 0, 0)
    edges.append(WeightedEdge(2, 2, -1))
    with assert_raises():
        _ = astar(3, edges, 0, 0)
    edges[0] = WeightedEdge(2, 1, 1)
    with assert_raises():
        _ = astar(
            3, edges, 0, 0, lambda (v: Int) -> Int64: Int64(2 if v == 2 else 0)
        )
    with assert_raises():
        _ = astar(
            3, edges, 0, 1, lambda (v: Int) -> Int64: Int64(-1 if v == 2 else 0)
        )
    with assert_raises():
        _ = astar(3, edges, 0, 1, lambda (v: Int) -> Int64: Int64(1))


def test_long_path_many_decreases() raises:
    var edges = List[WeightedEdge]()
    for v in range(4096):
        edges.append(WeightedEdge(v, v + 1, 1))
        edges.append(WeightedEdge(v, 4096, Int64(10000 - 2 * v)))
    var result = astar(4097, edges, 0, 4096)
    verify(result, 4097, edges, 0, 4096, 4096)
    assert_equal(result.settled, 4097)
    assert_true(result.relaxations >= 8190)


def _shaped(shape: Int, n: Int) -> List[WeightedEdge]:
    # Shape zero is a random multigraph with zero weights. Shape one makes
    # each spine vertex decrease every later key, the binary heap's worst case.
    var edges = List[WeightedEdge]()
    if shape:
        for u in range(n):
            if u + 1 < n:
                edges.append(WeightedEdge(u, u + 1, 1))
            for v in range(n - 1, u + 1, -1):
                edges.append(
                    WeightedEdge(u, v, Int64(3 * n * n - 2 * n * u - v))
                )
        return edges^
    var state = UInt64(n + 977)
    for _ in range(4 * n):
        state = state * 6364136223846793005 + 1442695040888963407
        var u = Int((state >> 33) % UInt64(n))
        var v = Int((state >> 17) % UInt64(n))
        edges.append(WeightedEdge(u, v, Int64((state >> 48) % 6)))
    return edges^


def test_queue_choice_keeps_paths_and_counts() raises:
    for shape in range(2):
        for n in [1, 2, 3, 17, 90]:
            var edges = _shaped(shape, n)
            for goal in range(n):
                var a = astar(n, edges, 0, goal)
                var b = astar[IndexedDijkstraQueue](n, edges, 0, goal)
                var expected = dijkstra(n, edges, 0).distances[goal]
                assert_equal(a.distance.or_else(-1), expected)
                assert_equal(b.distance.or_else(-1), expected)
                assert_equal(a.edge_indices, b.edge_indices)
                assert_equal(a.settled, b.settled)
                assert_equal(a.relaxations, b.relaxations)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
