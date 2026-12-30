"""Check an ordered selection by independently scanning the input log."""

from std.testing import assert_equal
from datastructures import GraphCopy


def arcs_for(mask: Int) -> List[Tuple[Int, Int]]:
    var arcs = List[Tuple[Int, Int]]()
    for i in range(9):
        if mask & (1 << i):
            arcs.append((i % 3, 2 - i // 3))
    if mask & 1:
        arcs.append((0, 2))
    return arcs^


def _index(order: List[Int], u: Int) -> Int:
    for i in range(len(order)):
        if order[i] == u:
            return i
    return -1


def check_copy(
    result: GraphCopy, n: Int, arcs: List[Tuple[Int, Int]], order: List[Int]
) raises:
    ref g = result.graph()
    assert_equal(g.vertex_count(), len(order))
    assert_equal(result.original_edge_count(), len(arcs))
    assert_equal(len(result.labels()), n)
    assert_equal(len(result.vertices()), len(order))
    for u in range(n):
        assert_equal(result.labels()[u], _index(order, u))
    var flat = 0
    for new_id in range(len(order)):
        var u = order[new_id]
        assert_equal(result.vertices()[new_id], u)
        var old = 0
        for arc in arcs:
            old += Int(arc[0] < u)
        var j = 0
        for arc in arcs:
            if arc[0] != u:
                continue
            var translated = _index(order, arc[1])
            if translated >= 0:
                assert_equal(g.neighbor_at(new_id, j), translated)
                assert_equal(result.positions()[flat], old)
                assert_equal(result.original_position(new_id, j), old)
                flat += 1
                j += 1
            old += 1
        assert_equal(g.out_degree(new_id), j)
    assert_equal(flat, g.edge_count())
    assert_equal(len(result.positions()), flat)
