from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import directed_euler_trail

comptime _Arcs = List[Tuple[Int, Int]]


def _possible(edges: _Arcs, u: Int, t: Int, mask: Int) -> Bool:
    if mask == 0:
        return t < 0 or t == u
    for i in range(len(edges)):
        if (
            mask & (1 << i)
            and edges[i][0] == u
            and _possible(edges, edges[i][1], t, mask ^ (1 << i))
        ):
            return True
    return False


def _check(n: Int, edges: _Arcs, s: Int, t: Int) raises:
    var possible = False
    for v in range(n):
        if (s < 0 or v == s) and _possible(edges, v, t, (1 << len(edges)) - 1):
            possible = True
    var a = directed_euler_trail(n, edges, s, t)
    assert_true(Bool(a) == possible)
    if not a:
        return
    ref p = a.value()
    assert_equal(len(p.vertices), len(edges) + 1)
    assert_equal(len(p.edge_ids), len(edges))
    assert_true(s < 0 or p.vertices[0] == s)
    assert_true(t < 0 or p.vertices[len(p.vertices) - 1] == t)
    var mask = 0
    for i in range(len(edges)):
        var id = p.edge_ids[i]
        assert_true(0 <= id and id < len(edges))
        assert_equal(edges[id][0], p.vertices[i])
        assert_equal(edges[id][1], p.vertices[i + 1])
        mask |= 1 << id
    assert_equal(mask, (1 << len(edges)) - 1)


def test_all_short_edge_lists() raises:
    var size = 1
    for m in range(5):
        for code in range(size):
            var x = code
            var g = _Arcs()
            for _ in range(m):
                g.append((x % 3, (x // 3) % 3))
                x //= 9
            for s in range(-1, 3):
                for t in range(-1, 3):
                    _check(3, g, s, t)
        size *= 9


def test_adversarial_order_and_disconnection() raises:
    _check(6, [(0, 1), (1, 2), (0, 4), (4, 5), (5, 0), (1, 1), (2, 2)], -1, -1)
    _check(4, [(1, 1), (2, 2), (2, 3), (3, 2)], -1, -1)
    _check(4, [(0, 1), (0, 1), (1, 0), (1, 0)], 1, 1)
    _check(4, [(0, 1), (0, 1), (1, 0), (1, 0)], 2, 2)


def test_empty_and_invalid() raises:
    var empty = directed_euler_trail(0, [])
    assert_true(Bool(empty))
    assert_equal(len(empty.value().vertices), 0)
    with assert_raises():
        _ = directed_euler_trail(0, [], 0)
    with assert_raises():
        _ = directed_euler_trail(2, [(0, 2)])
    with assert_raises():
        _ = directed_euler_trail(2, [], -2)
    with assert_raises():
        _ = directed_euler_trail(Int.max, [])


def test_deep_parallel_loops() raises:
    var g = _Arcs()
    for _ in range(65537):
        g.append((0, 0))
    var a = directed_euler_trail(1, g)
    for i in range(len(g)):
        assert_equal(a.value().edge_ids[i], i)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
