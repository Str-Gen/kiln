from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import UndirectedEdge, edge_betweenness, betweenness

comptime E = UndirectedEdge


def _walk(
    edges: List[E],
    u: Int,
    t: Int,
    seen: Int,
    mut path: List[Int],
    mut counts: List[Int],
):
    if u == t:
        if len(path) < counts[0]:
            counts[0] = len(path)
            for i in range(1, len(counts)):
                counts[i] = 0
        if len(path) == counts[0]:
            counts[1] += 1
            for i in path:
                counts[2 + i] += 1
        return
    if len(path) >= counts[0]:
        return
    for i in range(len(edges)):
        ref edge = edges[i]
        if edge.u != u and edge.v != u:
            continue
        var v = edge.v if edge.u == u else edge.u
        if seen & (1 << v):
            continue
        path.append(i)
        _walk(edges, v, t, seen | (1 << v), path, counts)
        _ = path.pop()


def _check(n: Int, edges: List[E]) raises:
    var expected = List[Float64](length=len(edges), fill=0)
    var path = List[Int]()
    var hops = 0
    var pairs = n * (n - 1) // 2
    for t in range(n):
        for s in range(t):
            var counts = List[Int](length=len(edges) + 2, fill=0)
            counts[0] = n
            _walk(edges, s, t, 1 << s, path, counts)
            if counts[1]:
                hops += counts[0]
                for i in range(len(edges)):
                    expected[i] += Float64(counts[2 + i]) / Float64(counts[1])
    var raw = edge_betweenness(n, edges)
    var scaled = edge_betweenness(n, edges, normalized=True)
    assert_equal(len(raw), len(edges))
    assert_equal(len(scaled), len(edges))
    var total = Float64(0)
    for i in range(len(edges)):
        assert_true(abs(raw[i] - expected[i]) <= 1e-12)
        assert_true(
            abs(scaled[i] - expected[i] / Float64(max(1, pairs))) <= 1e-13
        )
        assert_true(0 <= scaled[i] <= 1 + 1e-13)
        total += raw[i]
    assert_true(abs(total - Float64(hops)) <= 1e-11)


def test_all_simple_graphs_and_parallel_multiplicities() raises:
    for code in range(1024):
        var edges = List[E]()
        var bit = 0
        for v in range(5):
            for u in range(v):
                if code & (1 << bit):
                    edges.append(E(u, v))
                bit += 1
        _check(5, edges)
    var seed = UInt64(3901)
    for code in range(729):
        var edges = List[E]()
        var x = code
        for v in range(4):
            edges.append(E(v, v))
            for u in range(v):
                for i in range(x % 3):
                    edges.append(E(u, v) if i else E(v, u))
                x //= 3
        for i in range(len(edges) - 1, 0, -1):
            seed = seed * 6364136223846793005 + 1442695040888963407
            edges.swap_elements(i, Int(seed >> 32) % (i + 1))
        _check(5, edges)


def test_diamonds_bridges_and_symmetry() raises:
    var edges: List[E] = [
        E(0, 1),
        E(0, 1),
        E(0, 2),
        E(1, 3),
        E(3, 2),
        E(3, 4),
        E(4, 4),
    ]
    _check(6, edges)
    var scores = edge_betweenness(6, edges)
    assert_equal(scores[0], scores[1])
    assert_equal(scores[5], 4)
    assert_equal(scores[6], 0)
    edges.reverse()
    var reversed = edge_betweenness(6, edges)
    for i in range(len(edges)):
        assert_true(abs(scores[i] - reversed[len(edges) - i - 1]) <= 1e-12)
    edges.clear()
    assert_equal(scores[5], 4)
    _check(0, [])
    _check(1, [E(0, 0)])
    _check(2, [E(0, 1), E(1, 0), E(0, 1)])


def test_count_boundaries() raises:
    var chain = List[E]()
    for i in range(63):
        chain.append(E(i, i + 1))
        chain.append(E(i + 1, i))
    var scores = edge_betweenness(64, chain)
    for i in range(63):
        var expected = Float64((i + 1) * (63 - i)) * 0.5
        assert_equal(scores[2 * i], expected)
        assert_equal(scores[2 * i + 1], expected)
    chain.append(E(63, 64))
    chain.append(E(63, 64))
    with assert_raises():
        _ = edge_betweenness(65, chain)
    for n in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = edge_betweenness(n, [])
    for v in [-1, 3, Int.max]:
        with assert_raises():
            _ = edge_betweenness(3, [E(0, 1), E(0, v)])


def test_sparse_components_reset() raises:
    var e = List[E]()
    for i in range(0, 3000, 3):
        e.append(E(i, i + 1))
        e.append(E(i + 1, i + 2))
    var vertices = betweenness(65537, e)
    for i in range(len(vertices)):
        assert_equal(vertices[i], 1.0 if i < 3000 and i % 3 == 1 else 0.0)
    var raw = edge_betweenness(65537, e)
    for value in raw:
        assert_equal(value, 2)
    var scaled = edge_betweenness(65537, e, True)
    for value in scaled:
        assert_equal(value, 4.0 / (65537.0 * 65536.0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
