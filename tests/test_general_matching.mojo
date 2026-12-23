from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import UndirectedEdge, general_matching


def _best(rows: List[Int], mask: Int) -> Int:
    if mask == 0:
        return 0
    var u = 0
    while not (mask & (1 << u)):
        u += 1
    var rest = mask ^ (1 << u)
    var best = _best(rows, rest)
    for v in range(u + 1, len(rows)):
        if rest & rows[u] & (1 << v):
            best = max(best, 1 + _best(rows, rest ^ (1 << v)))
    return best


def _check(n: Int, e: List[UndirectedEdge]) raises:
    var rows = List[Int](length=n, fill=0)
    for a in e:
        rows[a.u] |= 1 << a.v
        rows[a.v] |= 1 << a.u
    var m = general_matching(n, e)
    var k = 0
    for i in range(n):
        var v = m[i]
        if v == -1:
            continue
        assert_true(0 <= v < n and i != v and (rows[i] & (1 << v)) != 0)
        assert_equal(m[v], i)
        if i < v:
            k += 1
    assert_equal(k, _best(rows, (1 << n) - 1))


def test_blossoms() raises:
    _check(0, [])
    for mask in range(32768):
        var e = List[UndirectedEdge]()
        var bit = 1
        for v in range(6):
            for u in range(v):
                if mask & bit:
                    e.append(UndirectedEdge(u, v))
                bit *= 2
        _check(6, e)
    var e = List[UndirectedEdge]()
    for i in range(9):
        e.append(UndirectedEdge(i, (i + 1) % 9))
    for j in [2, 4, 6, 8, 9, 0]:
        e.append(UndirectedEdge(0, j))
    _check(11, e)


def test_relabel_and_shuffle() raises:
    var state = UInt64(3001)
    for case_id in range(1024):
        var n = 7 + case_id % 5
        var p = List[Int]()
        for i in range(n):
            p.append(i)
            state = state * 6364136223846793005 + 1442695040888963407
            p.swap_elements(i, Int((state >> 32) % UInt64(i + 1)))
        var e = List[UndirectedEdge]()
        for v in range(n):
            for u in range(v + 1):
                state = state * 6364136223846793005 + 1442695040888963407
                if (state >> 32) % 7 < UInt64(1 + case_id % 4):
                    e.append(UndirectedEdge(p[u], p[v]))
                    if state % 7 == 0:
                        e.append(UndirectedEdge(p[v], p[u]))
        for i in range(len(e) - 1, 0, -1):
            state = state * 6364136223846793005 + 1442695040888963407
            e.swap_elements(i, Int((state >> 32) % UInt64(i + 1)))
        _check(n, e)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
