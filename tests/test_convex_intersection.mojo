from std.testing import TestSuite, assert_true, assert_raises, assert_equal
from datastructures.convex_intersection import _left, _before
from datastructures import (
    ConvexPolygon,
    IntPoint,
    RationalPoint,
    convex_hull,
    point_in_polygon,
    PointLocation,
    segment_intersection,
    doubled_signed_area,
    ring_convexity,
    ring_simplicity,
)

comptime P = IntPoint
comptime Q = RationalPoint
comptime W = SIMD[DType.int128, 1]


def _collect(a: List[P], b: List[P], mut hits: List[P]) raises:
    var rings: List[List[P]] = [b.copy()]
    for p in a:
        if point_in_polygon(p, rings) != PointLocation.outside:
            hits.append(P(840 * p.x, 840 * p.y))


def _model(a: List[P], b: List[P]) raises -> List[P]:
    # On the 3x3 lattice every nonzero determinant divides 840.
    var hits = List[P]()
    _collect(a, b, hits)
    _collect(b, a, hits)
    for i in range(len(a)):
        for j in range(len(b)):
            var h = segment_intersection(
                a[i], a[(i + 1) % len(a)], b[j], b[(j + 1) % len(b)]
            )
            if h.count:
                assert_equal(840 % h.denominator, 0)
                var factor = 840 // h.denominator
                hits.append(P(factor * Int(h.x), factor * Int(h.y)))
            if h.count == 2:
                hits.append(P(840 * h.end.x, 840 * h.end.y))
    return convex_hull(hits)


def _scaled(points: List[Q]) raises -> List[P]:
    var answer = List[P]()
    for p in points:
        assert_equal(840 % Int(p.denominator), 0)
        var k = 840 // Int(p.denominator)
        answer.append(P(k * Int(p.x), k * Int(p.y)))
    return answer^


def test_all_grid_polygons() raises:
    var shapes = List[List[P]]()
    var prepared = List[ConvexPolygon]()
    for mask in range(512):
        var points = List[P]()
        for i in range(9):
            if mask & (1 << i):
                points.append(P(i % 3, i // 3))
        var hull = convex_hull(points)
        if len(hull) >= 3 and len(hull) == len(points):
            prepared.append(ConvexPolygon(hull))
            shapes.append(hull^)
    assert_equal(len(shapes), 168)
    for i in range(len(shapes)):
        for j in range(i + 1):
            var expected = _model(shapes[i], shapes[j])
            var got = prepared[i].intersection(prepared[j])
            var swap = prepared[j].intersection(prepared[i])
            assert_equal(len(got), len(expected))
            assert_true(got == swap)
            for k in range(len(got)):
                assert_true(
                    got[k] == Q(W(expected[k].x), W(expected[k].y), 840)
                )
            var area = doubled_signed_area(_scaled(got))
            assert_equal(area, doubled_signed_area(_scaled(swap)))
            assert_equal(area, doubled_signed_area(expected))
            assert_equal(area > 0, len(got) >= 3)


def test_large_rationals_and_orientation() raises:
    var m = 1000000000
    var a: List[P] = [P(-m, -m), P(m, m - 1), P(-m, m)]
    var b: List[P] = [P(-m, m - 2), P(m, -m), P(m, m)]
    var first = ConvexPolygon(a)
    var second = ConvexPolygon(b)
    var expected = segment_intersection(a[0], a[1], b[0], b[1])
    assert_true(expected.denominator > 7000000000000000000)
    var crossing = Q(expected.x, expected.y, W(expected.denominator))
    var got = first.intersection(second)
    assert_true(crossing in got)
    assert_true(got == second.intersection(first))
    a.reverse()
    b.reverse()
    assert_true(got == ConvexPolygon(a).intersection(ConvexPolygon(b)))
    var box = ConvexPolygon([P(-m, -m), P(m, -m), P(m, m), P(-m, m)])
    assert_true(first.intersection(box) == first.intersection(first))


def test_redundant_vertices_and_reuse() raises:
    var ring: List[P] = [P(1, 0), P(0, 0), P(0, 1), P(2, 1), P(2, 0), P(1, 0)]
    var a = ConvexPolygon(ring)
    assert_equal(len(a), 4)
    var b = a.copy()
    ring.clear()
    var saved = a.intersection(b)
    assert_equal(len(saved), 4)
    assert_true(saved[0] == Q(0, 0))
    saved.clear()
    assert_equal(len(a.intersection(a)), 4)
    var touch = ConvexPolygon([P(2, 0), P(3, 0), P(2, 2)])
    var edge = touch.intersection(a)
    assert_equal(len(edge), 2)
    assert_true(edge[0] == Q(2, 0) and edge[1] == Q(2, 1))
    var tiny = ConvexPolygon([P(2, 1), P(3, 0), P(2, 2)])
    assert_equal(len(tiny.intersection(a)), 1)
    var far = ConvexPolygon([P(3, 1), P(4, 0), P(3, 2)])
    assert_equal(len(far.intersection(a)), 0)


def test_untrusted_polygon() raises:
    var bad: List[List[P]] = [
        [],
        [P(0, 0)],
        [P(0, 0), P(1, 1)],
        [P(0, 0), P(1, 0), P(2, 0)],
        [P(0, 0), P(2, 0), P(1, 1), P(2, 2), P(0, 2)],
        [P(0, 0), P(1, 1), P(0, 1), P(1, 0)],
        [P(0, 0), P(1, 0), P(0, Int.max)],
        [P(0, 0), P(1, 0), P(0, 1), P(0, 0), P(0, 0)],
    ]
    for path in bad:
        with assert_raises():
            _ = ConvexPolygon(path)


def test_homogeneous_determinants_and_near_ties() raises:
    var d = W(7999999999999999999)
    var m = W(1000000000) * d - 1
    var a = Q(-m, -m, d)
    var b = Q(m, -m, d)
    var c = Q(m, m, d)
    assert_true(_left(a, b, c))
    assert_true(not _left(a, c, b))
    # Three points within 1/d of the far corner.
    var p = Q(m - 1, m - 1, d)
    var q = Q(m, m - 1, d)
    assert_true(_before(p, q) and _before(q, c))
    assert_true(_left(p, q, c))
    assert_true(not _left(p, c, q))
    assert_true(not _left(a, p, c))


def _refusal(ring: List[P]) -> String:
    try:
        _ = ConvexPolygon(ring)
    except e:
        return String(e)
    return ""


def test_preparation_on_every_grid_walk() raises:
    var accepted = 0
    var count = 729
    for n in range(3, 6):
        for code in range(count):
            var digits = code
            var ring = List[P]()
            for _ in range(n):
                ring.append(P(digits % 3, digits // 3 % 3))
                digits //= 9
            var expected = String("")
            if not ring_simplicity(ring).simple:
                expected = "expected a simple polygon"
            elif not ring_convexity(ring).convex:
                expected = "expected a convex polygon"
            assert_equal(_refusal(ring), expected)
            if expected == "":
                accepted += 1
                assert_equal(len(ConvexPolygon(ring)), len(convex_hull(ring)))
        count *= 9
    assert_true(accepted > 1000)


def test_turns_that_go_round_twice() raises:
    var ring = convex_hull(
        [P(0, 3), P(4, 0), P(8, 3), P(6, 8), P(2, 8), P(4, 9)]
    )
    var n = len(ring)
    assert_equal(n, 6)
    assert_equal(_refusal(ring), "")
    var twice = List[P]()
    for i in range(2 * n):
        twice.append(ring[i % n].copy())
    assert_equal(_refusal(twice), "expected a simple polygon")
    # Every turn is to the left and no vertex repeats.
    var star: List[P] = [P(0, 3), P(8, 3), P(2, 8), P(4, 0), P(6, 8)]
    for _ in range(2):
        assert_equal(_refusal(star), "expected a simple polygon")
        star.reverse()


struct _Random:
    var state: UInt64

    def __init__(out self, seed: UInt64):
        self.state = seed

    def below(mut self, n: Int) -> Int:
        self.state = self.state * 6364136223846793005 + 1442695040888963407
        return Int((self.state >> 33) % UInt64(n))


def _shape(mut random: _Random, count: Int, side: Int) raises -> List[P]:
    # Points near a parabola pair give many corners. Others give few.
    var points = List[P]()
    var x = random.below(3 * side)
    var y = random.below(2 * side * side)
    for _ in range(count):
        var t = random.below(2 * side + 1) - side
        var up = Bool(random.below(2))
        var bend = side * side - t * t
        points.append(P(x + t, y + (bend if up else -bend)))
    return convex_hull(points)


def _outside(polygon: List[Q], p: Q) -> Bool:
    for i in range(len(polygon)):
        if _left(polygon[(i + 1) % len(polygon)], polygon[i], p):
            return True
    return False


def test_many_corners_against_all_contacts() raises:
    var random = _Random(56)
    var empty = 0
    var solid = 0
    for round in range(400):
        var side = [2, 9, 40, 15000][round % 4]
        var a = _shape(random, 3 + random.below(60), side)
        var b = _shape(random, 3 + random.below(60), side)
        if len(a) < 3 or len(b) < 3:
            continue
        var hits = List[Q]()
        for pair in range(2):
            var inner = a.copy() if pair else b.copy()
            var outer: List[List[P]] = [b.copy() if pair else a.copy()]
            for p in inner:
                if point_in_polygon(p, outer) != PointLocation.outside:
                    hits.append(Q(W(p.x), W(p.y)))
        for i in range(len(a)):
            for j in range(len(b)):
                var h = segment_intersection(
                    a[i], a[(i + 1) % len(a)], b[j], b[(j + 1) % len(b)]
                )
                if h.count:
                    hits.append(Q(h.x, h.y, W(h.denominator)))
        var first = ConvexPolygon(a)
        var second = ConvexPolygon(b)
        var got = first.intersection(second)
        assert_true(got == second.intersection(first))
        assert_equal(len(got) == 0, len(hits) == 0)
        for i in range(len(got)):
            assert_true(got[i] in hits)
            if i:
                assert_true(_before(got[0], got[i]))
            if len(got) > 2:
                assert_true(
                    _left(
                        got[i],
                        got[(i + 1) % len(got)],
                        got[(i + 2) % len(got)],
                    )
                )
        for p in hits:
            if len(got) > 2:
                assert_true(not _outside(got, p))
            else:
                assert_true(not _before(p, got[0]))
                assert_true(not _before(got[len(got) - 1], p))
        empty += Int(len(got) == 0)
        solid += Int(len(got) > 2)
    assert_true(empty > 20)
    assert_true(solid > 100)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
