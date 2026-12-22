from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import IntPoint, segment_intersection


def _on(a: IntPoint, b: IntPoint, p: IntPoint) -> Bool:
    return (p.x - a.x) * (b.y - a.y) == (p.y - a.y) * (b.x - a.x) and (
        p.x - a.x
    ) * (p.x - b.x) + (p.y - a.y) * (p.y - b.y) <= 0


def test_grid() raises:
    var g = List[IntPoint]()
    for i in range(9):
        g.append(IntPoint(i % 3, i // 3))
    for a in g:
        for b in g:
            for c in g:
                for d in g:
                    var h = segment_intersection(a, b, c, d)
                    var u = b.y - a.y
                    var v = a.x - b.x
                    var w = u * a.x + v * a.y
                    var p = d.y - c.y
                    var q = c.x - d.x
                    var r = p * c.x + q * c.y
                    var det = u * q - p * v
                    if det:
                        var x = w * q - r * v
                        var y = u * r - p * w
                        var yes = True
                        for z in [
                            (a.x, b.x, x),
                            (a.y, b.y, y),
                            (c.x, d.x, x),
                            (c.y, d.y, y),
                        ]:
                            if (z[2] - det * z[0]) * (z[2] - det * z[1]) > 0:
                                yes = False
                        assert_equal(h.count, Int(yes))
                        if yes:
                            assert_equal(Int(h.x) * det, x * h.denominator)
                            assert_equal(Int(h.y) * det, y * h.denominator)
                    else:
                        var lo = 100
                        var hi = -1
                        for t in g:
                            if _on(a, b, t) and _on(c, d, t):
                                lo = min(lo, t.x * 3 + t.y)
                                hi = max(hi, t.x * 3 + t.y)
                        assert_equal(
                            h.count, 0 if hi < 0 else 1 if hi == lo else 2
                        )
                        if hi >= 0:
                            assert_equal(3 * Int(h.x) + Int(h.y), lo)
                        if hi > lo:
                            assert_equal(3 * h.end.x + h.end.y, hi)


def test_large_exact_fraction() raises:
    comptime Wide = SIMD[DType.int128, 1]
    var m = 1000000000
    var a = IntPoint(-m, -m)
    var b = IntPoint(m, m)
    var c = IntPoint(-m, m)
    var d = IntPoint(m, -m)
    var center = segment_intersection(a, b, c, d)
    assert_equal(center.count, 1)
    assert_true(center.x == 0 and center.y == 0 and center.denominator > 0)
    # Opposite diagonal shifted at one end. Solving x = y gives the
    # reduced coordinate m/(4m-1). The determinants approach 8e18.
    d.y += 1
    for flip in range(8):
        var p = [a.copy(), b.copy(), c.copy(), d.copy()]
        var i = (flip & 1) + (2 if flip & 4 else 0)
        var j = ((flip >> 1) & 1) + (0 if flip & 4 else 2)
        var h = segment_intersection(p[i], p[i ^ 1], p[j], p[j ^ 1])
        assert_equal(h.count, 1)
        assert_true(h.x == h.y and h.denominator > 0)
        assert_true(h.x * Wide(4 * m - 1) == Wide(m) * Wide(h.denominator))
    # A translated intersection with an unreduced numerator beyond Int64.
    var high = segment_intersection(
        IntPoint(-m, m - 1),
        IntPoint(m, m - 1),
        IntPoint(m, -m),
        IntPoint(m - 1, m),
    )
    assert_equal(high.count, 1)
    assert_true(high.y == Wide(m - 1) * Wide(high.denominator))
    assert_true(
        high.x * Wide(2 * m)
        == Wide(2 * m * (m - 1) + 1) * Wide(high.denominator)
    )
    with assert_raises():
        _ = segment_intersection(a, b, c, IntPoint(Int.min, 0))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
