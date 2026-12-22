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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
