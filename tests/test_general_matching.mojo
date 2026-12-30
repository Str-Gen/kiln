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


def _cardinality(n: Int, edges: List[UndirectedEdge]) raises -> Int:
    var mate = general_matching(n, edges)
    assert_equal(len(mate), n)
    var used = List[Bool](length=n, fill=False)
    for e in edges:
        if e.u != e.v and mate[e.u] == e.v:
            assert_equal(mate[e.v], e.u)
            used[e.u] = True
            used[e.v] = True
    var covered = 0
    for v in range(n):
        assert_equal(used[v], mate[v] != -1)
        covered += Int(used[v])
    return covered // 2


def _tutte_rank(n: Int, edges: List[UndirectedEdge], mut state: UInt64) -> Int:
    # The rank of a skew-symmetric matrix with one random unknown per edge
    # is twice the matching number, except with probability below n/p.
    comptime P = UInt64(2147483647)
    var a = List[UInt64](length=n * n, fill=0)
    for e in edges:
        if e.u != e.v:
            state = state * 6364136223846793005 + 1442695040888963407
            var x = (state >> 32) % (P - 1) + 1
            a[e.u * n + e.v] = (a[e.u * n + e.v] + x) % P
            a[e.v * n + e.u] = (a[e.v * n + e.u] + P - x) % P
    var rank = 0
    for column in range(n):
        var pivot = rank
        while pivot < n and a[pivot * n + column] == 0:
            pivot += 1
        if pivot == n:
            continue
        if pivot != rank:
            for j in range(n):
                a.swap_elements(rank * n + j, pivot * n + j)
        # Fermat inverse of the pivot.
        var inverse = UInt64(1)
        var power = a[rank * n + column]
        var exponent = P - 2
        while exponent:
            if exponent & 1:
                inverse = inverse * power % P
            power = power * power % P
            exponent >>= 1
        for i in range(rank + 1, n):
            var factor = a[i * n + column] * inverse % P
            if factor:
                for j in range(column, n):
                    var drop = factor * a[rank * n + j] % P
                    a[i * n + j] = (a[i * n + j] + P - drop) % P
        rank += 1
    return rank


def test_against_tutte_matrix_rank() raises:
    var state = UInt64(7305)
    for trial in range(240):
        var n = 12 + trial % 47
        var edges = List[UndirectedEdge]()
        var kind = trial % 4
        for _ in range(n * (4 if kind == 3 else 3) // 2):
            state = state * 6364136223846793005 + 1442695040888963407
            var word = Int(state >> 33)
            var u = word % n
            var v = (word >> 8) % n
            if kind == 1:
                # Short chords produce many overlapping odd cycles.
                v = min(n - 1, u + 1 + (word >> 8) % 3)
            elif kind == 2:
                # A few hubs leave many odd components exposed.
                v = (word >> 8) % 5
            edges.append(UndirectedEdge(u, v))
        assert_equal(2 * _cardinality(n, edges), _tutte_rank(n, edges, state))


def test_long_and_nested_blossoms() raises:
    for n in [2, 3, 4, 5, 101, 5000, 20001]:
        var path = List[UndirectedEdge]()
        for v in range(n - 1):
            path.append(UndirectedEdge(v, v + 1))
        assert_equal(_cardinality(n, path), n // 2)
        # One odd or even cycle.
        path.append(UndirectedEdge(n - 1, 0))
        assert_equal(_cardinality(n, path), n // 2)
        # Chords of length two nest a blossom at every step.
        for v in range(n - 2):
            path.append(UndirectedEdge(v + 2, v))
        assert_equal(_cardinality(n, path), n // 2)
        path.reverse()
        assert_equal(_cardinality(n, path), n // 2)
    # Triangles in a row, joined at alternating corners, and a pendant
    # vertex at each end. The last search crosses every blossom.
    var count = 3000
    var n = 3 * count + 2
    var edges = List[UndirectedEdge]()
    for t in range(count):
        var a = 3 * t
        edges.append(UndirectedEdge(a, a + 1))
        edges.append(UndirectedEdge(a + 1, a + 2))
        edges.append(UndirectedEdge(a, a + 2))
        if t:
            edges.append(UndirectedEdge(a - 1, a))
    edges.append(UndirectedEdge(0, n - 2))
    edges.append(UndirectedEdge(n - 3, n - 1))
    assert_equal(_cardinality(n, edges), n // 2)
    # Isolated triangles stay exposed and are searched only once each.
    var hub = List[UndirectedEdge]()
    for t in range(2000):
        for i in range(3):
            hub.append(UndirectedEdge(3 * t + i, 3 * t + (i + 1) % 3))
        hub.append(UndirectedEdge(6000, 3 * t))
    assert_equal(_cardinality(6001, hub), 2001)


def test_rejected_inputs() raises:
    with assert_raises():
        _ = general_matching(-1, [])
    for bad in [Int.min, -1, 2, Int.max]:
        with assert_raises():
            _ = general_matching(2, [UndirectedEdge(0, bad)])
        with assert_raises():
            _ = general_matching(2, [UndirectedEdge(bad, 0)])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
