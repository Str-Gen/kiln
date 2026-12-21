from std.testing import assert_equal, assert_true, assert_raises, TestSuite
from datastructures import BipartiteEdge, hopcroft_karp, CapacityEdge, max_flow


def check(left: Int, right: Int, edges: List[BipartiteEdge]) raises:
    var result = hopcroft_karp(left, right, edges)
    assert_equal(len(result.left_mate), left)
    assert_equal(len(result.right_mate), right)
    assert_equal(len(result.pairs), result.cardinality)
    var covered_left = List[Bool](length=left, fill=False)
    var covered_right = List[Bool](length=right, fill=False)
    var previous = -1
    for u in result.cover_left:
        assert_true(u > previous and u < left)
        covered_left[u] = True
        previous = u
    previous = -1
    for v in result.cover_right:
        assert_true(v > previous and v < right)
        covered_right[v] = True
        previous = v
    assert_equal(
        len(result.cover_left) + len(result.cover_right), result.cardinality
    )
    var position = 0
    for u in range(left):
        var v = result.left_mate[u]
        assert_true(v >= -1 and v < right)
        if v == -1:
            continue
        assert_equal(result.right_mate[v], u)
        assert_equal(result.pairs[position].left, u)
        assert_equal(result.pairs[position].right, v)
        position += 1
        var found = False
        for edge in edges:
            found |= edge.left == u and edge.right == v
        assert_true(found)
    assert_equal(position, result.cardinality)
    for v in range(right):
        var u = result.right_mate[v]
        assert_true(u >= -1 and u < left)
        if u != -1:
            assert_equal(result.left_mate[u], v)
    var network = List[CapacityEdge]()
    var source = left + right
    var sink = source + 1
    for u in range(left):
        network.append(CapacityEdge(source, u, 1))
    for v in range(right):
        network.append(CapacityEdge(left + v, sink, 1))
    for edge in edges:
        assert_true(covered_left[edge.left] or covered_right[edge.right])
        network.append(CapacityEdge(edge.left, left + edge.right, 1))
    assert_equal(
        Int(max_flow(sink + 1, network, source, sink).value), result.cardinality
    )
    var repeated = hopcroft_karp(left, right, edges)
    for u in range(left):
        assert_equal(repeated.left_mate[u], result.left_mate[u])
    var copied = result.copy()
    if left > 0:
        copied.left_mate[0] = -2
        assert_true(result.left_mate[0] >= -1)


def test_exhaustive() raises:
    for left in range(4):
        for right in range(4):
            for mask in range(1 << (left * right)):
                var edges = List[BipartiteEdge]()
                for u in range(left):
                    for v in range(right):
                        if mask & (1 << (u * right + v)):
                            edges.append(BipartiteEdge(u, v))
                check(left, right, edges)


def test_deterministic_multigraphs() raises:
    var state = UInt64(20261005)
    for sample in range(300):
        var left = sample % 17
        var right = (sample * 7) % 19
        var edges = List[BipartiteEdge]()
        if left > 0 and right > 0:
            for _ in range(sample % 101):
                state = state * 6364136223846793005 + 1442695040888963407
                edges.append(
                    BipartiteEdge(
                        Int((state >> 32) % UInt64(left)),
                        Int((state >> 16) % UInt64(right)),
                    )
                )
        check(left, right, edges)


def test_long_augmenting_path() raises:
    # First phase matches i->i, leaving the last left vertex to force a
    # length 2*n-1 augmenting path in the next phase.
    var n = 20000
    var edges = List[BipartiteEdge]()
    for u in range(n - 1):
        edges.append(BipartiteEdge(u, u))
        edges.append(BipartiteEdge(u, u + 1))
    edges.append(BipartiteEdge(n - 1, 0))
    var result = hopcroft_karp(n, n, edges)
    assert_equal(result.cardinality, n)
    assert_equal(len(result.cover_left), n)
    assert_equal(len(result.cover_right), 0)
    for u in range(n - 1):
        assert_equal(result.left_mate[u], u + 1)
    assert_equal(result.left_mate[n - 1], 0)


def test_boundaries_and_ownership() raises:
    var empty = List[BipartiteEdge]()
    check(100, 0, empty)
    check(0, 100, empty)
    with assert_raises():
        _ = hopcroft_karp(-1, 0, empty)
    with assert_raises():
        _ = hopcroft_karp(0, -1, empty)
    with assert_raises():
        _ = hopcroft_karp(Int.max, 1, empty)
    with assert_raises():
        _ = hopcroft_karp(1, Int.max, empty)
    var edges: List[BipartiteEdge] = [BipartiteEdge(0, 0), BipartiteEdge(0, 0)]
    check(1, 1, edges)
    var result = hopcroft_karp(1, 1, edges)
    assert_equal(len(edges), 2)
    edges[0].left = 99
    assert_equal(result.pairs[0].left, 0)
    for bad in range(4):
        var invalid: List[BipartiteEdge] = [BipartiteEdge(0, 0)]
        if bad == 0:
            invalid[0].left = -1
        elif bad == 1:
            invalid[0].left = 1
        elif bad == 2:
            invalid[0].right = -1
        else:
            invalid[0].right = 1
        with assert_raises():
            _ = hopcroft_karp(1, 1, invalid)
    with assert_raises():
        _ = hopcroft_karp(0, 0, edges)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
