from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import UndirectedEdge, betweenness


def _paths(
    e: List[UndirectedEdge],
    u: Int,
    t: Int,
    mask: Int,
    depth: Int,
    mut counts: List[Int],
):
    if u == t:
        if depth < counts[0]:
            counts[0] = depth
            for i in range(1, len(counts)):
                counts[i] = 0
        if depth == counts[0]:
            counts[1] += 1
            for i in range(5):
                counts[2 + i] += (mask >> i) & 1
        return
    for a in e:
        if a.u != u and a.v != u:
            continue
        var v = a.u + a.v - u
        if not (mask & (1 << v)):
            _paths(e, v, t, mask | (1 << v), depth + 1, counts)


def test_scores() raises:
    for mask in range(1024):
        var edges = List[UndirectedEdge]()
        var bit = 1
        for v in range(5):
            for u in range(v):
                if mask & bit:
                    edges.append(UndirectedEdge(u, v))
                bit *= 2
        var expected = List[Float64](length=5, fill=0)
        for t in range(5):
            for s in range(t):
                var c = List[Int](length=7, fill=0)
                c[0] = 6
                _paths(edges, s, t, 1 << s, 0, c)
                if c[1]:
                    for i in range(5):
                        if i != s and i != t:
                            expected[i] += Float64(c[i + 2]) / Float64(c[1])
        var raw = betweenness(5, edges)
        var scaled = betweenness(5, edges, True)
        for i in range(5):
            assert_true(abs(raw[i] - expected[i]) < 1e-12)
            assert_true(abs(scaled[i] * 6 - expected[i]) < 1e-12)
    var e = List[UndirectedEdge]()
    for i in range(64):
        for _ in range(2):
            e.append(UndirectedEdge(i, i + 1))
    with assert_raises():
        _ = betweenness(65, e)
    assert_equal(len(betweenness(0, [])), 0)


def test_parallel_path_credits() raises:
    # Enumerate each parallel copy independently. Relabel four active
    # vertices among five, including an isolate in the normalization.
    var seed = UInt64(3101)
    for code in range(729):
        var e = List[UndirectedEdge]()
        var x = code
        for v in range(4):
            var b = (3 * v + code) % 5
            e.append(UndirectedEdge(b, b))
            for u in range(v):
                for _ in range(x % 3):
                    e.append(UndirectedEdge((3 * u + code) % 5, b))
                x //= 3
        for i in range(len(e) - 1, 0, -1):
            seed = seed * 6364136223846793005 + 1442695040888963407
            e.swap_elements(i, Int((seed >> 32) % UInt64(i + 1)))
        var expected = List[Float64](length=5, fill=0)
        for t in range(5):
            for s in range(t):
                var c = List[Int](length=7, fill=0)
                c[0] = 6
                _paths(e, s, t, 1 << s, 0, c)
                if c[1]:
                    for i in range(5):
                        if i != s and i != t:
                            expected[i] += Float64(c[i + 2]) / Float64(c[1])
        var raw = betweenness(5, e)
        var scaled = betweenness(5, e, True)
        for v in range(5):
            assert_true(abs(raw[v] - expected[v]) < 1e-12)
            assert_true(abs(6 * scaled[v] - expected[v]) < 1e-12)
    var chain = List[UndirectedEdge]()
    for i in range(63):
        for _ in range(2):
            chain.append(UndirectedEdge(i, i + 1))
    var scores = betweenness(64, chain)
    for v in range(64):
        assert_equal(scores[v], Float64(v * (63 - v)))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
