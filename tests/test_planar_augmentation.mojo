"""Deletion witnesses, rotation preservation and independent face counts."""

from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)

from datastructures import (
    UndirectedEdge,
    augment_biconnected_planar,
    graph_blocks,
    is_planar_rotation,
    planarity,
)

comptime E = UndirectedEdge


def _parts(n: Int, edges: List[E], omit: Int) -> Int:
    var labels = List[Int](length=n, fill_with=lambda i: i)
    var count = n - Int(omit >= 0)
    for e in edges:
        if e.u == omit or e.v == omit:
            continue
        var left = labels[e.u]
        var right = labels[e.v]
        if left != right:
            count -= 1
            for i in range(n):
                if labels[i] == left:
                    labels[i] = right
    return count


def _faces(n: Int, edges: List[E], rows: List[List[Int]]) raises:
    # Walk in the opposite direction to the library successor map.
    var prev = List[Int](length=2 * len(edges), fill=-1)
    for v in range(n):
        var k = len(rows[v])
        for i in range(k):
            var d = rows[v][i]
            assert_true(0 <= d < len(prev))
            assert_equal(prev[d], -1)
            assert_equal(edges[d // 2].u if d % 2 == 0 else edges[d // 2].v, v)
            prev[d] = rows[v][(i + k - 1) % k]
    var faces = Int(not len(edges))
    var used = List[Bool](length=len(prev), fill=False)
    for start in range(len(prev)):
        if used[start]:
            continue
        faces += 1
        var d = start
        while not used[d]:
            used[d] = True
            assert_true(prev[d ^ 1] >= 0)
            d = prev[d ^ 1]
        assert_equal(d, start)
    assert_equal(n + faces, 2 + len(edges))


def _verify(n: Int, edges: List[E], rows: List[List[Int]]) raises:
    var result = augment_biconnected_planar(n, edges, rows)
    assert_true(is_planar_rotation(n, result.edges, result.rotation))
    _faces(n, result.edges, result.rotation)
    for i in range(len(edges)):
        assert_equal(result.edges[i].u, edges[i].u)
        assert_equal(result.edges[i].v, edges[i].v)
    var expected = 0
    var blocks = graph_blocks(n, result.edges)
    for v in range(n):
        var parts = _parts(n, edges, v)
        expected += max(0, parts - 1)
        assert_true(_parts(n, result.edges, v) <= 1)
        assert_false(blocks.articulation[v])
        var original = List[Int]()
        for d in rows[v]:
            if parts <= 1 or edges[d // 2].u != edges[d // 2].v:
                original.append(d)
        if parts > 1:
            for i in range(len(edges)):
                if edges[i].u == v and edges[i].v == v:
                    original.append(2 * i)
                    original.append(2 * i + 1)
        var filtered = List[Int]()
        for d in result.rotation[v]:
            if d < 2 * len(edges):
                filtered.append(d)
        assert_equal(filtered, original)
    assert_equal(len(result.edges), len(edges) + expected)
    for i in range(len(edges), len(result.edges)):
        var a = result.edges[i].u
        var b = result.edges[i].v
        assert_true(a != b)
        for j in range(i):
            var u = result.edges[j].u
            var v = result.edges[j].v
            assert_false((a == u and b == v) or (a == v and b == u))
    var again = augment_biconnected_planar(n, result.edges, result.rotation)
    assert_equal(len(again.edges), len(result.edges))
    assert_equal(again.rotation, result.rotation)


def test_connected_simple_rotations() raises:
    for n in range(1, 6):
        for mask in range(1 << (n * (n - 1) // 2)):
            var edges = List[E]()
            var bit = 1
            for v in range(n):
                for u in range(v):
                    if mask & bit:
                        edges.append(E(v, u))
                    bit *= 2
            if _parts(n, edges, -1) != 1:
                continue
            var drawing = planarity(n, edges)
            if not drawing.is_planar:
                continue
            _verify(n, edges, drawing.rotation)
            for ref row in drawing.rotation:
                row.reverse()
                if len(row) > 1:
                    var first = row.pop(0)
                    row.append(first)
            _verify(n, edges, drawing.rotation)


def test_adjacent_cuts_parallel_branches_and_separating_loops() raises:
    _verify(4, [E(0, 1), E(1, 2), E(2, 3)], [[0], [1, 2], [3, 4], [5]])
    _verify(3, [E(0, 1), E(0, 2), E(1, 0)], [[0, 2, 5], [1, 4], [3]])
    _verify(3, [E(0, 0), E(0, 1), E(0, 2)], [[0, 2, 1, 4], [3], [5]])
    _verify(1, [E(0, 0), E(0, 0)], [[2, 1, 0, 3]])
    # A path with a long row of independent leaves on each side.
    var tree = List[E]()
    for i in range(1, 25):
        tree.append(E(i, i - 1 if i < 9 else i % 9))
    _verify(25, tree, planarity(25, tree).rotation)


def test_invalid_rotations_and_graphs() raises:
    with assert_raises():
        _ = augment_biconnected_planar(0, [], [])
    with assert_raises():
        _ = augment_biconnected_planar(2, [], [[], []])
    with assert_raises():
        _ = augment_biconnected_planar(2, [E(1, 2)], [[0], [1]])
    with assert_raises():
        _ = augment_biconnected_planar(2, [E(0, 1)], [[1], [0]])
    with assert_raises():
        _ = augment_biconnected_planar(2, [E(0, 1)], [[0, 0], []])
    with assert_raises():
        _ = augment_biconnected_planar(2, [E(0, 1)], [[0], [-1]])
    with assert_raises():
        _ = augment_biconnected_planar(2, [E(0, 1)], [[0]])
    with assert_raises():
        _ = augment_biconnected_planar(1, [E(0, 0), E(0, 0)], [[0, 2, 1, 3]])


def test_deep_path_and_star() raises:
    comptime n = 4097
    for star in [False, True]:
        var edges = List[E]()
        for i in range(1, n):
            edges.append(E(0 if star else i - 1, i))
        var drawing = planarity(n, edges)
        var result = augment_biconnected_planar(n, edges, drawing.rotation)
        assert_equal(len(result.edges), 2 * n - 3)
        _faces(n, result.edges, result.rotation)
        for cut in graph_blocks(n, result.edges).articulation:
            assert_false(cut)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
