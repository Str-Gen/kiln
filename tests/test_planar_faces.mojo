from std.collections import Set
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    UndirectedEdge,
    planarity,
    planar_faces,
    graph_blocks,
    connected_components,
)

comptime E = UndirectedEdge


def _check(n: Int, edges: List[E], rows: List[List[Int]]) raises:
    var faces = planar_faces(n, edges, rows)
    assert_equal(n - len(edges) + len(faces), 2)
    var seen = Set[Int]()
    var face_of = List[Int](length=2 * len(edges), fill=-1)
    var previous = -1
    for i in range(len(faces)):
        var k = len(faces[i])
        if not k:
            assert_equal(n, 1)
            assert_equal(len(edges), 0)
            continue
        assert_true(faces[i][0] > previous)
        previous = faces[i][0]
        for j in range(k):
            var d = faces[i][j]
            assert_true(faces[i][0] <= d < 2 * len(edges))
            assert_true(d not in seen)
            seen.add(d)
            face_of[d] = i
            var v = edges[d // 2].v if d % 2 == 0 else edges[d // 2].u
            var pos = 0
            while pos < len(rows[v]) and rows[v][pos] != (d ^ 1):
                pos += 1
            assert_true(pos < len(rows[v]))
            assert_equal(
                faces[i][(j + 1) % k], rows[v][(pos + 1) % len(rows[v])]
            )
    assert_equal(len(seen), 2 * len(edges))
    var cuts = graph_blocks(n, edges)
    for i in range(len(edges)):
        assert_equal(face_of[2 * i] == face_of[2 * i + 1], cuts.bridge[i])


def test_all_short_multigraph_logs_and_mirrors() raises:
    var pairs: List[E] = [E(0, 0), E(1, 1), E(2, 2), E(0, 1), E(2, 0), E(1, 2)]
    var count = 1
    for k in range(6):
        for code in range(count):
            var value = code
            var edges = List[E]()
            for _ in range(k):
                edges.append(pairs[value % 6].copy())
                value //= 6
            if connected_components(3, edges) != [0, 0, 0]:
                continue
            var r = planarity(3, edges)
            _check(3, edges, r.rotation)
            for i in range(3):
                r.rotation[i].reverse()
            _check(3, edges, r.rotation)
        count *= 6


def test_all_four_loop_rotations() raises:
    var edges: List[E] = [E(0, 0), E(0, 0), E(0, 0), E(0, 0)]
    var valid = 0
    for code in range(40320):
        var source: List[Int] = [0, 1, 2, 3, 4, 5, 6, 7]
        var row = List[Int]()
        var value = code
        for i in range(8, 0, -1):
            row.append(source.pop(value % i))
            value //= i
        # A bouquet embeds in the sphere iff its paired endpoints
        # are non-interleaving around the one vertex.
        var stack = List[Int]()
        for d in row:
            if len(stack) and stack[len(stack) - 1] == d // 2:
                _ = stack.pop()
            else:
                stack.append(d // 2)
        var rows: List[List[Int]] = [row^]
        if len(stack):
            with assert_raises():
                _ = planar_faces(1, edges, rows)
        else:
            _check(1, edges, rows)
            valid += 1
    assert_equal(valid, 14 * 24 * 16)


def test_one_vertex_bridges_and_snapshot() raises:
    var single = planar_faces(1, [], [[]])
    assert_equal(len(single), 1)
    assert_equal(len(single[0]), 0)
    var edges: List[E] = [E(0, 1), E(1, 2), E(2, 0), E(2, 3)]
    var rows: List[List[Int]] = [[0, 5], [1, 2], [3, 4, 6], [7]]
    _check(4, edges, rows)
    var faces = planar_faces(4, edges, rows)
    rows.clear()
    edges.clear()
    assert_equal(faces[0], [0, 2, 4])
    assert_equal(faces[1], [1, 5, 6, 7, 3])


def test_large_hub_and_rejections() raises:
    var edges = List[E]()
    for i in range(65536):
        edges.append(E(0, i + 1))
    var r = planarity(65537, edges)
    var faces = planar_faces(65537, edges, r.rotation)
    assert_equal(len(faces), 1)
    assert_equal(len(faces[0]), 131072)
    for i in range(131072):
        assert_equal(faces[0][i], i)
    with assert_raises():
        _ = planar_faces(0, [], [])
    with assert_raises():
        _ = planar_faces(2, [], [[], []])
    with assert_raises():
        _ = planar_faces(3, [E(0, 1)], [[0], [1], []])
    with assert_raises():
        _ = planar_faces(2, [E(0, 1)], [[0], [0]])
    with assert_raises():
        _ = planar_faces(2, [E(0, 1)], [[1], [0]])
    with assert_raises():
        _ = planar_faces(2, [E(0, 1)], [[0], [Int.min]])
    with assert_raises():
        _ = planar_faces(2, [E(0, 1)], [[0], []])
    with assert_raises():
        _ = planar_faces(2, [E(0, 2)], [[0], [1]])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
