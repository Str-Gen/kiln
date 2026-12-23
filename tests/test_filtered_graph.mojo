from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import CSRGraph, filtered_graph


def _check(n: Int, arcs: List[Tuple[Int, Int]]) raises:
    var g = CSRGraph(n, arcs)
    var m = len(arcs)
    for bits in range(1 << m):
        var keep = List[Bool](
            length=m, fill_with=lambda i: Bool((bits >> i) & 1)
        )
        var view = filtered_graph(g, keep)
        var a = view.copy()
        var expected = List[Tuple[Int, Int]]()
        var ids = List[Int]()
        var row = 0
        for u in range(n):
            for arc in arcs:
                if arc[0] == u:
                    if keep[row]:
                        expected.append((u, arc[1]))
                        ids.append(row)
                    row += 1
        var model = CSRGraph(n, expected)
        var output = view.materialize()
        assert_equal(a.vertex_count(), n)
        assert_equal(output.vertex_count(), n)
        assert_equal(view.edge_count(), len(expected))
        assert_equal(output.edge_count(), len(expected))
        var k = 0
        for v in range(n):
            var j = 0
            var iterator = a.edges(v)
            for e in iterator:
                assert_equal(e.edge_id, ids[k])
                assert_equal(e.destination, model.neighbor_at(v, j))
                assert_equal(e.destination, output.neighbor_at(v, j))
                j += 1
                k += 1
            assert_equal(j, model.out_degree(v))
            assert_equal(j, a.out_degree(v))
            var repeats = 0
            for _ in iterator:
                repeats += 1
            assert_equal(repeats, j)
        assert_equal(k, len(ids))


def test_all_masks() raises:
    _check(0, [])
    _check(4, [])
    _check(
        5,
        [
            (1, 2),
            (0, 1),
            (2, 2),
            (1, 2),
            (4, 1),
            (1, 1),
            (0, 1),
            (1, 0),
            (4, 2),
            (1, 3),
        ],
    )
    for bits in range(81):
        var x = bits
        var arcs = List[Tuple[Int, Int]]()
        for u in range(2):
            for v in range(2):
                for _ in range(x % 3):
                    arcs.append((u, v))
                x //= 3
        _check(2, arcs)


def test_bad_row_and_mask() raises:
    var g = CSRGraph(2, [(1, 0)])
    var mask: List[Bool] = [True]
    var view = filtered_graph(g, mask)
    for v in [Int.min, -1, 2, Int.max]:
        with assert_raises():
            _ = view.edges(v)
        with assert_raises():
            _ = view.out_degree(v)
    with assert_raises():
        _ = filtered_graph(g, [])
    with assert_raises():
        _ = filtered_graph(g, [True, False])


def test_sparse_row_and_detached_copy() raises:
    var n = 65537
    var g = CSRGraph(2, List[Tuple[Int, Int]](length=n, fill=(1, 0)))
    var mask = List[Bool](length=n, fill=False)
    mask[n - 1] = True
    var view = filtered_graph(g, mask)
    var owned = view.materialize()
    for e in view.edges(1):
        assert_equal(e.edge_id, n - 1)
    mask.clear()
    _ = g^
    assert_equal(owned.out_degree(1), 1)
    assert_equal(owned.neighbor_at(1, 0), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
