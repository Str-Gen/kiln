from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    WeightedEdge,
    WeightedPath,
    loopless_paths,
    IndexedDijkstraQueue,
)

comptime W = SIMD[DType.int128, 1]


def _verify(
    n: Int, edges: List[WeightedEdge], s: Int, t: Int, path: WeightedPath
) raises:
    assert_equal(len(path.vertices), len(path.edge_ids) + 1)
    assert_equal(path.vertices[0], s)
    assert_equal(path.vertices[len(path.vertices) - 1], t)
    var seen = List[Bool](length=n, fill=False)
    var sum = W(0)
    for i in range(len(path.vertices)):
        var v = path.vertices[i]
        assert_true(v >= 0 and v < n)
        assert_false(seen[v])
        seen[v] = True
        if i:
            var id = path.edge_ids[i - 1]
            assert_true(id >= 0 and id < len(edges))
            assert_equal(edges[id].source, path.vertices[i - 1])
            assert_equal(edges[id].destination, v)
            sum += W(edges[id].weight)
    assert_equal(sum, path.weight)


def _visit(
    edges: List[WeightedEdge],
    u: Int,
    t: Int,
    mask: Int,
    cost: Int,
    mut lengths: List[Int],
):
    if u == t:
        lengths.append(cost)
        return
    for e in edges:
        if e.source == u and not ((mask >> e.destination) & 1):
            _visit(
                edges,
                e.destination,
                t,
                mask | (1 << e.destination),
                cost + Int(e.weight),
                lengths,
            )


def _check(n: Int, edges: List[WeightedEdge], s: Int, t: Int) raises:
    var lengths = List[Int]()
    _visit(edges, s, t, 1 << s, 0, lengths)
    sort(lengths)
    var actual = loopless_paths(n, edges, s, t, Int.max)
    assert_equal(len(actual), len(lengths))
    for i in range(len(lengths)):
        _verify(n, edges, s, t, actual[i])
        assert_equal(actual[i].weight, W(lengths[i]))
        for j in range(i):
            assert_true(actual[i].edge_ids != actual[j].edge_ids)
    for k in [0, 1, 2, len(actual) // 2, len(actual) + 1]:
        var partial = loopless_paths(n, edges, s, t, k)
        assert_equal(len(partial), min(k, len(actual)))
        for i in range(len(partial)):
            assert_equal(partial[i].edge_ids, actual[i].edge_ids)


def test_all_four_vertex_edge_masks() raises:
    for mask in range(4096):
        var edges = List[WeightedEdge]()
        var bit = 0
        for u in range(4):
            for v in range(4):
                if u != v:
                    if (mask >> bit) & 1:
                        edges.append(WeightedEdge(u, v, Int64((u * 5 + v) % 3)))
                    bit += 1
        _check(4, edges, 0, 3)


def test_loops_parallel_zero_cycles_and_exhaustion() raises:
    var edges = List[WeightedEdge]()
    for u in range(5):
        for v in range(5):
            edges.append(WeightedEdge(u, v, 0))
            if v == u + 1:
                edges.append(WeightedEdge(u, v, 0))
    _check(5, edges, 0, 4)
    _check(5, edges, 4, 0)
    _check(5, edges, 3, 3)
    _check(2, [], 0, 1)
    _check(1, [], 0, 0)


def test_seeded_directed_multigraphs() raises:
    var s = UInt64(11201)
    for _ in range(192):
        var edges = List[WeightedEdge]()
        for _ in range(16):
            s = s * 6364136223846793005 + 1442695040888963407
            edges.append(
                WeightedEdge(Int(s >> 32) % 6, Int(s >> 16) % 6, Int64(s % 8))
            )
        _check(6, edges, 0, 5)


def test_overflow_and_invalid() raises:
    var edges: List[WeightedEdge] = [
        WeightedEdge(1, 2, Int64.max),
        WeightedEdge(0, 1, Int64.max),
        WeightedEdge(0, 2, 1),
    ]
    var answer = loopless_paths(3, edges, 0, 2, 3)
    assert_equal(len(answer), 2)
    assert_equal(answer[1].weight, 2 * W(Int64.max))
    edges.clear()
    var ids: List[Int] = [1, 0]
    assert_equal(answer[1].edge_ids, ids)
    with assert_raises():
        _ = loopless_paths(1, [], 0, 0, -1)
    with assert_raises():
        _ = loopless_paths(0, [], 0, 0, 0)
    with assert_raises():
        _ = loopless_paths(2, [WeightedEdge(1, 0, -1)], 0, 1, 0)
    with assert_raises():
        _ = loopless_paths(2, [WeightedEdge(2, 0, 1)], 0, 1, 1)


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


def test_queue_choice_keeps_order() raises:
    for shape in range(2):
        for n in [1, 2, 3, 12, 24]:
            var edges = _shaped(shape, n)
            var a = loopless_paths(n, edges, 0, n - 1, 25)
            var b = loopless_paths[IndexedDijkstraQueue](n, edges, 0, n - 1, 25)
            assert_equal(len(a), len(b))
            for i in range(len(a)):
                assert_equal(a[i].edge_ids, b[i].edge_ids)
                assert_equal(a[i].weight, b[i].weight)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
