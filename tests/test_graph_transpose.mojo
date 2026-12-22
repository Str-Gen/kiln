from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    AdjacencyListGraph,
    CSRGraph,
    DirectedGraph,
    GraphTranspose,
)


def _check[G: DirectedGraph](g: G) raises:
    var n = g.vertex_count()
    var rev = GraphTranspose(g)
    var again = GraphTranspose(rev.graph())
    assert_equal(rev.graph().vertex_count(), n)
    assert_equal(again.graph().vertex_count(), n)
    var m = len(rev.positions())
    # Pack (source, destination, id) in mixed radix on these small inputs.
    var model = List[Int]()
    var back = List[Int]()
    var twice = List[Int]()
    for u in range(n):
        for j in range(g.out_degree(u)):
            var v = g.neighbor_at(u, j)
            model.append((u * n + v) * m + len(model))
    assert_equal(len(model), m)
    for v in range(n):
        var prev = -1
        for j in range(rev.graph().out_degree(v)):
            var u = rev.graph().neighbor_at(v, j)
            var k = rev.original_position(v, j)
            assert_equal(rev.positions()[len(back)], k)
            assert_true(prev < k and k < m)
            prev = k
            back.append((u * n + v) * m + k)
        for j in range(again.graph().out_degree(v)):
            var u = again.graph().neighbor_at(v, j)
            var k = again.original_position(v, j)
            assert_true(0 <= k < m)
            twice.append((v * n + u) * m + rev.positions()[k])
    sort(model)
    sort(back)
    sort(twice)
    assert_equal(model, back)
    assert_equal(model, twice)


def test_all_ternary_three_vertex_multigraphs() raises:
    _check(CSRGraph(0, []))
    for code in range(19683):
        var arcs = List[Tuple[Int, Int]]()
        var x = code
        for k in range(9):
            var p = k * 7 % 9
            for _ in range(x % 3):
                arcs.append((p // 3, p % 3))
            x //= 3
        _check(CSRGraph(3, arcs))


def test_interleaved_rows_and_ownership() raises:
    var g = AdjacencyListGraph(5)
    for pair in [(3, 4), (1, 3), (3, 3), (1, 4), (3, 4), (0, 4), (1, 4)]:
        g.add_edge(pair[0], pair[1])
    _check(g)
    var r = GraphTranspose(g)
    g.add_edge(4, 4)
    var expected: List[Int] = [0, 2, 3, 4, 6]
    for i in range(len(expected)):
        assert_equal(r.original_position(4, i), expected[i])
    assert_equal(r.graph().out_degree(4), 5)
    for bad in [Int.min, -1, 5, Int.max]:
        with assert_raises():
            _ = r.original_position(bad, 0)
        with assert_raises():
            _ = r.original_position(4, bad)
    with assert_raises():
        _ = r.original_position(2, 0)


def test_seeded_skewed_and_parallel() raises:
    var s = UInt64(2601)
    var g = AdjacencyListGraph(513)
    for i in range(32768):
        s = s * 6364136223846793005 + 1442695040888963407
        var x = Int(s >> 32)
        g.add_edge(x % 511, 0 if i % 4 else (x >> 12) % 511)
    _check(g)
    _check(g.to_csr())


@fieldwise_init
struct _BadRows(DirectedGraph):
    var n: Int
    var d: Int
    var endpoint: Int

    def vertex_count(self) -> Int:
        return self.n

    def out_degree(self, vertex: Int) raises -> Int:
        return self.d

    def neighbor_at(self, vertex: Int, index: Int) raises -> Int:
        return self.endpoint


def test_reject_sizes_and_bad_neighbors() raises:
    for n in [-1, Int.max]:
        with assert_raises():
            _ = GraphTranspose(_BadRows(n, 0, 0))
    for d in [-1, Int.max]:
        with assert_raises():
            _ = GraphTranspose(_BadRows(2, d, 0))
    for endpoint in [Int.min, -1, 2, Int.max]:
        with assert_raises():
            _ = GraphTranspose(_BadRows(2, 1, endpoint))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
