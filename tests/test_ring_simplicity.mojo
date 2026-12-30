from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import IntPoint, ring_simplicity, segment_intersection
from datastructures.ring_simplicity import (
    _PAIRWISE,
    _first_conflict,
    _sweep_conflict,
)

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
    # These rings are below the cutoff, so also drive the large-ring path.
    if n >= 3 and (witness[0] < 0 or witness[0] != witness[1]):
        assert_equal(_sweep_conflict(Span(ring)[:n]), witness[0] >= 0)
        var first = _first_conflict(Span(ring)[:n])
        assert_equal(first.first_edge, witness[0])
        assert_equal(first.second_edge, witness[1])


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


struct _Random:
    var state: UInt64

    def __init__(out self, seed: UInt64):
        self.state = seed

    def below(mut self, n: Int) -> Int:
        self.state = self.state * 6364136223846793005 + 1442695040888963407
        return Int((self.state >> 33) % UInt64(n))


def _compare_pairwise(ring: List[P]) raises -> Bool:
    # Rings without closure or zero-length edges.
    var n = len(ring)
    var witness = (-1, -1)
    for i in range(n):
        for j in range(i + 1, n):
            var hit = segment_intersection(
                ring[i], ring[(i + 1) % n], ring[j], ring[(j + 1) % n]
            )
            if hit.count != Int(j == i + 1 or j - i == n - 1):
                witness = (i, j)
                break
        if witness[0] >= 0:
            break
    var result = ring_simplicity(ring)
    assert_equal(result.simple, witness[0] < 0)
    assert_equal(result.first_edge, witness[0])
    assert_equal(result.second_edge, witness[1])
    return result.simple


def _comb(teeth: Int, height: Int) -> List[P]:
    # Vertical sides, shared abscissas and long collinear runs.
    var ring: List[P] = [P(0, -1), P(2 * teeth, -1)]
    for i in range(teeth, 0, -1):
        ring.append(P(2 * i, height))
        ring.append(P(2 * i - 1, height))
        ring.append(P(2 * i - 1, 0))
        ring.append(P(2 * i - 2, 0))
    return ring^


def test_sweep_against_all_pairs() raises:
    var random = _Random(53)
    var simple = 0
    var crossed = 0
    for round in range(300):
        var teeth = (_PAIRWISE - 8) // 4 + round % 9
        var ring = _comb(teeth, 1 + random.below(20))
        var n = len(ring)
        assert_true(_compare_pairwise(ring))
        # Rotate, turn, reflect and then disturb one or two vertices.
        var start = random.below(n)
        var turned = List[P]()
        for i in range(n):
            ref p = ring[(start + i) % n]
            var q = P(p.y, p.x) if round & 1 else p.copy()
            if round & 2:
                q = P(q.x + 3 * q.y, q.y - q.x)
            turned.append(q^)
        if round & 4:
            turned.reverse()
        assert_true(_compare_pairwise(turned))
        for _ in range(1 + random.below(2)):
            var at = random.below(n)
            turned[at].x += random.below(5) - 2
            turned[at].y += random.below(5) - 2
        var distinct = True
        for i in range(n):
            distinct = distinct and not _equal(turned[i], turned[(i + 1) % n])
        if distinct:
            if _compare_pairwise(turned):
                simple += 1
            else:
                crossed += 1
    assert_true(simple > 20 and crossed > 20)


def test_large_rings_and_last_pair() raises:
    var m = 1000000000
    var ring = _comb(2000, m)
    assert_true(ring_simplicity(ring).simple)
    # Only the final tooth reaches the final edge, which closes the ring.
    var n = len(ring)
    ring[n - 1] = P(-1, -2)
    ring[n - 2].y = 1
    var hit = ring_simplicity(ring)
    assert_true(hit.simple)
    ring[n - 1] = P(3, -2)
    hit = ring_simplicity(ring)
    assert_equal(hit.first_edge, 0)
    assert_equal(hit.second_edge, n - 2)
    # Repeated visits to a center are not neighbors in the ring.
    var star = List[P]()
    for i in range(100):
        star.append(P(0, 0))
        star.append(P(2 * i, 100))
        star.append(P(2 * i + 1, 100))
    hit = ring_simplicity(star)
    assert_equal(hit.first_edge, 0)
    assert_equal(hit.second_edge, 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
