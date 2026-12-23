from std.math import sqrt
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import IntPoint, enclosing_disk


def _distance(p: IntPoint, x: Float64, y: Float64) -> Float64:
    var dx = Float64(p.x) - x
    var dy = Float64(p.y) - y
    return sqrt(dx * dx + dy * dy)


def _candidate(
    p: List[IntPoint], i: Int, x: Float64, y: Float64, mut best: Float64
):
    var r = _distance(p[i], x, y)
    for v in p:
        if _distance(v, x, y) > r + 1e-10:
            return
    best = min(best, r)


def _direct(p: List[IntPoint]) -> Float64:
    var best = Float64(1e30)
    for i in range(len(p)):
        var a = Float64(p[i].x)
        var b = Float64(p[i].y)
        _candidate(p, i, a, b, best)
        for j in range(i):
            var x = Float64(p[j].x) - a
            var y = Float64(p[j].y) - b
            _candidate(p, i, a + x / 2, b + y / 2, best)
            for k in range(j):
                var u = Float64(p[k].x) - a
                var v = Float64(p[k].y) - b
                var den = 2 * (x * v - y * u)
                if den == 0:
                    continue
                var h = x * x + y * y
                var q = u * u + v * v
                _candidate(
                    p,
                    i,
                    a + (v * h - y * q) / den,
                    b + (x * q - u * h) / den,
                    best,
                )
    return best


def _check(p: List[IntPoint]) raises:
    var r = enclosing_disk(p)
    assert_true(Bool(r) == (len(p) > 0))
    if not r:
        return
    ref d = r.value()
    assert_true(1 <= len(d.support) and len(d.support) <= 3)
    var support = List[IntPoint]()
    for i in d.support:
        assert_true(0 <= i and i < len(p))
        support.append(p[i].copy())
        assert_true(
            abs(_distance(p[i], d.center_x, d.center_y) - d.radius) <= 1e-10
        )
    for pt in p:
        assert_true(d.contains(pt))
        assert_true(_distance(pt, d.center_x, d.center_y) <= d.radius + 1e-10)
    assert_true(abs(d.radius - _direct(p)) <= 1e-10)
    assert_true(abs(d.radius - _direct(support)) <= 1e-10)


def test_all_grid_masks() raises:
    for mask in range(512):
        var p = List[IntPoint]()
        for i in range(9):
            if mask & (1 << i):
                p.append(IntPoint(i % 3 - 1, i // 3 - 1))
        _check(p)
        p.reverse()
        if len(p):
            p.append(p[0].copy())
        _check(p)


def test_seeded_circles_and_clouds() raises:
    var s = UInt64(12401)
    var circle: List[IntPoint] = [
        IntPoint(-5, 0),
        IntPoint(-3, 4),
        IntPoint(-4, -3),
        IntPoint(4, 3),
        IntPoint(0, 5),
        IntPoint(3, -4),
        IntPoint(5, 0),
        IntPoint(4, -3),
    ]
    for _ in range(512):
        var p = List[IntPoint]()
        var q = List[IntPoint]()
        for _ in range(10):
            s = s * 6364136223846793005 + 1442695040888963407
            p.append(IntPoint(Int(s % 41) - 20, Int((s >> 25) % 41) - 20))
            q.append(circle[Int((s >> 32) % 8)].copy())
        _check(p)
        _check(q)
    _check([IntPoint(0, 0), IntPoint(1, 1), IntPoint(2, 2), IntPoint(-9, -9)])


def test_large_and_nearly_collinear() raises:
    var b = 1000000000
    var p: List[IntPoint] = [
        IntPoint(-b, -b),
        IntPoint(b, b),
        IntPoint(b, -b),
        IntPoint(-b, b),
        IntPoint(b - 1, b - 2),
    ]
    var r = enclosing_disk(p)
    assert_true(
        abs(r.value().radius - Float64(b) * sqrt(Float64(2))) <= 0.000004
    )
    for x in p:
        assert_true(r.value().contains(x))
    var thin = enclosing_disk(
        [IntPoint(-b, 0), IntPoint(b, 0), IntPoint(b - 1, 1)]
    )
    assert_equal(thin.value().radius, Float64(b))
    var shifted = enclosing_disk(
        [IntPoint(b, b), IntPoint(b - 4, b), IntPoint(b - 2, b - 3)]
    )
    assert_true(abs(shifted.value().radius - 13.0 / 6.0) < 1e-10)
    assert_true(shifted.value().contains(IntPoint(b, b)))


def test_limits() raises:
    with assert_raises():
        _ = enclosing_disk([IntPoint(Int.max, 0)])
    var r = enclosing_disk([IntPoint(0, 0)])
    assert_true(not r.value().contains(IntPoint(1, 0)))
    assert_true(r.value().contains(IntPoint(1, 0), 1.0))
    with assert_raises():
        _ = r.value().contains(IntPoint(0, 0), -1.0)
    with assert_raises():
        _ = r.value().contains(
            IntPoint(0, 0), bitcast[.float64](UInt64(0x7FF8000000000000))
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
