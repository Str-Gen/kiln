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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
