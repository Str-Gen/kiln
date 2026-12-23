from std.math import gcd
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import IntPoint, RationalPoint, polygon_centroid

comptime W = SIMD[DType.int128, 1]
comptime Big = SIMD[DType.int256, 1]
comptime P = IntPoint


def _check(ring: List[P]) raises:
    # Accumulate signed triangles anchored at the first vertex, with
    # their own barycentres. Compare cross products before reduction.
    var sx = Big(0)
    var sy = Big(0)
    var scale = Big(0)
    ref a = ring[0]
    for i in range(2, len(ring)):
        ref b = ring[i - 1]
        ref c = ring[i]
        var area = Big(b.x - a.x) * Big(c.y - a.y) - Big(c.x - a.x) * Big(
            b.y - a.y
        )
        sx += area * Big(a.x + b.x + c.x)
        sy += area * Big(a.y + b.y + c.y)
        scale += 3 * area
    var r = polygon_centroid(ring)
    assert_true(r.denominator > 0)
    assert_true(Big(r.x) * scale == sx * Big(r.denominator))
    assert_true(Big(r.y) * scale == sy * Big(r.denominator))
    var path = ring.copy()
    path.append(path[0].copy())
    assert_true(polygon_centroid(path) == r)
    path.reverse()
    assert_true(polygon_centroid(path) == r)


def test_triangles_and_notches() raises:
    for i in range(729):
        var a = P(i % 3, i // 3 % 3)
        var b = P(i // 9 % 3, i // 27 % 3)
        var c = P(i // 81 % 3, i // 243 % 3)
        if (b.x - a.x) * (c.y - a.y) == (b.y - a.y) * (c.x - a.x):
            continue
        var triangle: List[P] = [a.copy(), b.copy(), c.copy()]
        var got = polygon_centroid(triangle)
        assert_true(
            got == RationalPoint(W(a.x + b.x + c.x), W(a.y + b.y + c.y), 3)
        )
        _check(triangle)
    for w in range(2, 10):
        for h in range(2, 10):
            for x in range(1, w):
                for y in range(1, h):
                    var poly: List[P] = [
                        P(0, 0),
                        P(w, 0),
                        P(w, y),
                        P(x, y),
                        P(x, h),
                        P(0, h),
                    ]
                    var c = polygon_centroid(poly)
                    var cut = (w - x) * (h - y)
                    var expected = RationalPoint(
                        W(w * w * h - cut * (w + x)),
                        W(h * h * w - cut * (h + y)),
                        W(2 * (w * h - cut)),
                    )
                    assert_true(c == expected)
                    _check(poly)


def test_thin_large_and_wide_denominator() raises:
    var b = 1000000000
    var thin: List[P] = [P(-b, -b), P(b, b - 1), P(b - 1, b - 2)]
    _check(thin)
    assert_true(polygon_centroid(thin) == RationalPoint(W(b - 1), W(b - 3), 3))
    var clipped: List[P] = [
        P(-b, -b),
        P(b, -b),
        P(b, b - 1),
        P(b - 1, b),
        P(-b, b),
    ]
    var c = polygon_centroid(clipped)
    assert_equal(c.x, W(1 - 3 * b))
    assert_equal(c.y, c.x)
    assert_equal(c.denominator, 3 * (8 * W(b) * W(b) - 1))
    assert_true(c.denominator > W(Int.max))
    _check(clipped)
    var large: List[P] = [P(-b, -b), P(b, -b)]
    for i in range(32769):
        large.append(P(b - i * 50000, b - i % 2))
    large.append(P(-b, b))
    _check(large)


def test_reduction_and_extremes() raises:
    for a in range(-10, 11):
        for b in range(-10, 11):
            for d in range(1, 20):
                var g = gcd(gcd(a, b), d)
                var p = RationalPoint(W(a), W(b), W(d))
                assert_equal(p.x, W(a // g))
                assert_equal(p.y, W(b // g))
                assert_equal(p.denominator, W(d // g))
    var u = RationalPoint(W.min, 0, 2)
    assert_equal(u.x, W.min // 2)
    assert_equal(u.denominator, W(1))
    var v = RationalPoint(W.min, W.max, W.max)
    assert_equal(v.x, W.min)
    assert_equal(v.denominator, W.max)
    assert_true(RationalPoint(0, 0, W.max) == RationalPoint(0, 0))
    for d in [W.min, W(-1), W(0)]:
        with assert_raises():
            _ = RationalPoint(0, 0, d)


def test_zero_area_and_out_of_bounds() raises:
    with assert_raises():
        _ = polygon_centroid([])
    with assert_raises():
        _ = polygon_centroid([P(5, 5)])
    with assert_raises():
        _ = polygon_centroid([P(0, 1), P(1, 3), P(2, 5)])
    with assert_raises():
        _ = polygon_centroid([P(0, 0), P(0, 1), P(Int.min, 5)])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
