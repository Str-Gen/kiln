from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import IntPoint, ring_simplicity

comptime P = IntPoint


def _equal(a: P, b: P) -> Bool:
    return a.x == b.x and a.y == b.y


def _bad(a: P, b: P, c: P, d: P, adjacent: Bool) -> Bool:
    # On a 3x3 grid every isolated intersection has parameter
    # denominator <= 8. Collinear overlap contains an endpoint of
    # one segment, hence a parameter with denominator <= 2 on ab.
    for den in range(1, 9):
        for num in range(den + 1):
            var x = a.x * (den - num) + b.x * num
            var y = a.y * (den - num) + b.y * num
            if adjacent and (
                (num == 0 and _equal(a, d)) or (num == den and _equal(b, c))
            ):
                continue
            if x < den * min(c.x, d.x) or x > den * max(c.x, d.x):
                continue
            if y < den * min(c.y, d.y) or y > den * max(c.y, d.y):
                continue
            if (x - den * c.x) * (d.y - c.y) == (y - den * c.y) * (d.x - c.x):
                return True
    return False


def _check(ring: List[P]) raises:
    var n = len(ring)
    if n > 1 and _equal(ring[0], ring[n - 1]):
        n -= 1
    var result = ring_simplicity(ring)
    var witness = (-1, -1)
    if n >= 3:
        for i in range(n):
            if _equal(ring[i], ring[(i + 1) % n]):
                witness = (i, i)
                break
        if witness[0] < 0:
            for i in range(n):
                for j in range(i + 1, n):
                    if _bad(
                        ring[i],
                        ring[(i + 1) % n],
                        ring[j],
                        ring[(j + 1) % n],
                        j == i + 1 or j - i == n - 1,
                    ):
                        witness = (i, j)
                        break
                if witness[0] >= 0:
                    break
    assert_equal(result.simple, n >= 3 and witness[0] < 0)
    assert_equal(result.first_edge, witness[0])
    assert_equal(result.second_edge, witness[1])


def test_every_grid_walk_through_five_points() raises:
    var count = 1
    for n in range(6):
        for code in range(count):
            var digits = code
            var ring = List[P]()
            for _ in range(n):
                ring.append(P(digits % 3, digits // 3 % 3))
                digits //= 9
            _check(ring)
        count *= 9


def test_closure_and_extreme_edges() raises:
    var m = 1000000000
    var p: List[P] = [P(-m, -m), P(0, -m), P(m, -m), P(m, m), P(-m, m)]
    assert_true(ring_simplicity(p).simple)
    p.append(p[0].copy())
    assert_true(ring_simplicity(p).simple)
    p.append(p[0].copy())
    var bad = ring_simplicity(p)
    assert_equal(bad.first_edge, 5)
    assert_equal(bad.second_edge, 5)
    assert_equal(len(p), 7)
    var bow = ring_simplicity([P(-m, -m), P(m, m), P(-m, m), P(m, -m)])
    assert_equal(bow.first_edge, 0)
    assert_equal(bow.second_edge, 2)
    var fold = ring_simplicity([P(0, 0), P(1, 0), P(1, 1), P(2, 1), P(2, 0)])
    assert_equal(fold.first_edge, 0)
    assert_equal(fold.second_edge, 4)


def test_late_errors_and_long_collinear_chain() raises:
    for bad in [Int.min, -1000000001, 1000000001, Int.max]:
        with assert_raises():
            _ = ring_simplicity([P(bad, 0)])
        with assert_raises():
            _ = ring_simplicity([P(0, 0), P(0, 0), P(1, 0), P(1, bad)])
    var path = List[P]()
    for x in range(1025):
        path.append(P(x, 0))
    path.append(P(1024, 1))
    path.append(P(0, 1))
    assert_true(ring_simplicity(path).simple)
    path.reverse()
    assert_true(ring_simplicity(path).simple)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
