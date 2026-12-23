from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import UndirectedEdge, strong_orientation


def _reach(n: Int, g: List[UndirectedEdge], skip: Int = -1) -> Bool:
    if n == 0:
        return False
    var mask = 1
    for _ in range(n):
        for i in range(len(g)):
            if i != skip:
                var bits = (1 << g[i].u) | (1 << g[i].v)
                if mask & bits:
                    mask |= bits
    return mask == (1 << n) - 1


def _check(n: Int, g: List[UndirectedEdge]) raises:
    var r = strong_orientation(n, g)
    var connected = _reach(n, g)
    var bridge = -1
    if connected:
        for i in range(len(g)):
            if not _reach(n, g, i):
                bridge = i
                break
    assert_true(r.connected == connected)
    assert_equal(r.bridge_id, bridge)
    assert_true(r.success() == (connected and bridge < 0))
    if not r.success():
        assert_equal(len(r.arcs), 0)
        return
    assert_equal(len(r.arcs), len(g))
    for i in range(len(g)):
        var u, v = r.arcs[i]
        assert_true(
            (u == g[i].u and v == g[i].v) or (u == g[i].v and v == g[i].u)
        )
    for direction in range(2):
        var mask = 1
        for _ in range(n):
            for e in r.arcs:
                var u = e[0] if not direction else e[1]
                var v = e[1] if not direction else e[0]
                if mask & (1 << u):
                    mask |= 1 << v
        assert_equal(mask, (1 << n) - 1)


def test_all_simple_graphs() raises:
    for n in range(7):
        for mask in range(1 << (n * (n - 1) // 2)):
            var g = List[UndirectedEdge]()
            var bit = 1
            for i in range(n):
                for j in range(i):
                    if mask & bit:
                        g.append(UndirectedEdge(i, j))
                    bit <<= 1
            _check(n, g)


def test_parallel_bridges_and_loops() raises:
    var g: List[UndirectedEdge] = [
        UndirectedEdge(1, 1),
        UndirectedEdge(1, 0),
        UndirectedEdge(0, 1),
        UndirectedEdge(1, 2),
    ]
    _check(3, g)
    g.append(UndirectedEdge(2, 1))
    _check(3, g)
    _check(4, g)
    _check(1, [UndirectedEdge(0, 0)])
    with assert_raises():
        _ = strong_orientation(1, g)
    with assert_raises():
        _ = strong_orientation(-1, [])


def test_deep_cycle() raises:
    var g = List[UndirectedEdge]()
    for i in range(65537):
        g.append(UndirectedEdge(i, (i + 1) % 65537))
    var r = strong_orientation(65537, g)
    assert_true(r.success())
    for i in range(len(g)):
        assert_equal(r.arcs[i][0], i)
        assert_equal(r.arcs[i][1], (i + 1) % 65537)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
