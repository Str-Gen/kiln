from std.math import gcd
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import IntPoint, RationalPoint, project_to_segment

comptime P = IntPoint
comptime W = SIMD[DType.int128, 1]
comptime Big = SIMD[DType.int256, 1]


def _check(p: P, a: P, b: P) raises:
    var r = project_to_segment(p, a, b)
    var s = project_to_segment(p, b, a)
    assert_true(r.point == s.point)
    assert_equal(r.squared_numerator, s.squared_numerator)
    assert_equal(r.squared_denominator, s.squared_denominator)
    assert_true(r.squared_denominator > 0 and r.squared_numerator >= 0)
    var d = Big(r.point.denominator)
    assert_true(d > 0)
    var px = Big(p.x) * d - Big(r.point.x)
    var py = Big(p.y) * d - Big(r.point.y)
    var ax = Big(a.x) * d - Big(r.point.x)
    var ay = Big(a.y) * d - Big(r.point.y)
    var bx = Big(b.x) * d - Big(r.point.x)
    var by = Big(b.y) * d - Big(r.point.y)
    # Collinear and between. The support line through the candidate
    # perpendicular to the residual must exclude p from the segment.
    assert_true(ax * by == ay * bx)
    assert_true(ax * bx + ay * by <= 0)
    assert_true(px * ax + py * ay <= 0)
    assert_true(px * bx + py * by <= 0)
    assert_true(
        (px * px + py * py) * Big(r.squared_denominator)
        == Big(r.squared_numerator) * d * d
    )
    if r.squared_numerator <= W(Int.max):
        assert_equal(
            gcd(Int(r.squared_numerator), Int(r.squared_denominator)), 1
        )


def test_every_grid_triple() raises:
    var points = List[P]()
    for x in range(-2, 3):
        for y in range(-2, 3):
            points.append(P(x, y))
    for p in points:
        for a in points:
            for b in points:
                _check(p, a, b)


def test_exact_interior_and_clamps() raises:
    var a = P(0, 0)
    var b = P(2, 1)
    var r = project_to_segment(P(1, 1), a, b)
    assert_true(r.point == RationalPoint(6, 3, 5))
    assert_equal(r.squared_numerator, W(1))
    assert_equal(r.squared_denominator, W(5))
    for x in [P(-1, 2), P(-2, -3), P(0, 0)]:
        assert_true(project_to_segment(x, a, b).point == RationalPoint(0, 0))
    for x in [P(1, 3), P(2, 1), P(4, 4)]:
        assert_true(project_to_segment(x, a, b).point == RationalPoint(2, 1))
    var same = project_to_segment(P(6, -2), b, b)
    assert_true(same.point == RationalPoint(2, 1))
    assert_equal(same.squared_numerator, W(25))
    assert_equal(same.squared_denominator, W(1))


def test_large_and_pathological_projections() raises:
    var m = 1000000000
    var points = List[P]()
    for x in [-m, -m + 1, 0, m - 1, m]:
        for y in [-m, -m + 1, 0, m - 1, m]:
            points.append(P(x, y))
    for p in points:
        for a in points:
            for b in points:
                _check(p, a, b)
    var s = UInt64(5101)
    var wide = False
    for _ in range(2048):
        var v = List[P]()
        for _ in range(3):
            s = s * 6364136223846793005 + 1442695040888963407
            v.append(
                P(Int(s >> 32) % (2 * m + 1) - m, Int(s >> 1) % (2 * m + 1) - m)
            )
        _check(v[0], v[1], v[2])
        wide |= project_to_segment(v[0], v[1], v[2]).squared_numerator > W(
            Int.max
        )
    assert_true(wide)


def test_bad_points_even_on_degenerate_segments() raises:
    var a = P(1, 2)
    for x in [-1000000001, 1000000001, Int.min, Int.max]:
        with assert_raises():
            _ = project_to_segment(P(x, 0), a, a)
        with assert_raises():
            _ = project_to_segment(a, P(0, x), a)
        with assert_raises():
            _ = project_to_segment(a, a, P(x, 0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
