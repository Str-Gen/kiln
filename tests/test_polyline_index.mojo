from std.math import hypot, inf, nan, nextafter, sqrt
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import IntPoint, PolylineIndex
from datastructures.polyline_index import _advance
from datastructures.weighted_histogram import _Sum

comptime P = IntPoint


def _direct(points: List[P], path: PolylineIndex, d: Float64) raises:
    var actual = path.point_at(d)
    var accumulated = Float64(0)
    var x = Float64(points[len(points) - 1].x)
    var y = Float64(points[len(points) - 1].y)
    for i in range(1, len(points)):
        ref a = points[i - 1]
        ref b = points[i]
        var segment = hypot(Float64(a.x - b.x), Float64(a.y - b.y))
        if segment > 0 and accumulated + segment >= d:
            var t = (d - accumulated) / segment
            x = (1 - t) * Float64(a.x) + t * Float64(b.x)
            y = (1 - t) * Float64(a.y) + t * Float64(b.y)
            break
        accumulated += segment
    var bound = Float64(2.0e-13) * max(Float64(1), path.total_length())
    assert_true(abs(actual.coords[0] - x) <= bound)
    assert_true(abs(actual.coords[1] - y) <= bound)


def test_every_short_grid_path() raises:
    for code in range(6561):
        var points = List[P]()
        var word = code
        for _ in range(4):
            points.append(P(word % 3 - 1, (word // 3) % 3 - 1))
            word //= 9
        var path = PolylineIndex(points)
        assert_equal(len(path), 4)
        for i in range(4):
            var s = path.prefix_length(i)
            var hit = path.point_at(s)
            assert_equal(hit.coords[0], Float64(points[i].x))
            assert_equal(hit.coords[1], Float64(points[i].y))
            if s > 0:
                _direct(points, path, nextafter(s, Float64(0)))
            if s < path.total_length():
                _direct(points, path, nextafter(s, inf[.float64]()))
        for i in range(17):
            _direct(points, path, Float64(i) * path.total_length() / 16)


def test_repeated_points_and_snapshot() raises:
    var source = List[P]()
    for _ in range(65537):
        source.append(P(4, 3))
    source.append(P(1, -1))
    source.append(P(1, -1))
    source.append(P(1, -7))
    var path = PolylineIndex(source)
    var copy = path.copy()
    source.clear()
    path = PolylineIndex([P(0, 1)])
    assert_equal(path.total_length(), Float64(0))
    assert_equal(path.point_at(-0.0).coords[1], Float64(1))
    assert_equal(copy.total_length(), Float64(11))
    assert_equal(copy.prefix_length(65536), Float64(0))
    assert_equal(copy.prefix_length(65537), Float64(5))
    assert_equal(copy.prefix_length(65538), Float64(5))
    assert_equal(copy.point_at(2.5).coords[0], Float64(2.5))
    assert_equal(copy.point_at(8).coords[1], Float64(-4))
    assert_equal(copy.point_at(11).coords[1], Float64(-7))


def test_irrational_accumulation_and_endpoints() raises:
    var points = List[P]()
    for i in range(65537):
        points.append(P(i, i))
    var path = PolylineIndex(points)
    var unit = sqrt(Float64(2))
    for i in range(65537):
        var target = Float64(i) * unit
        assert_true(abs(path.prefix_length(i) - target) <= 2.0e-11)
        assert_equal(path.point_at(path.prefix_length(i)).coords[1], Float64(i))
    var b = 1000000000
    var wide = PolylineIndex([P(-b, -b), P(b, b), P(b - 1, b)])
    assert_equal(wide.point_at(0).coords[0], Float64(-b))
    assert_equal(wide.point_at(wide.prefix_length(1)).coords[0], Float64(b))
    assert_equal(wide.point_at(wide.total_length()).coords[0], Float64(b - 1))
    assert_true(
        abs(wide.point_at(wide.prefix_length(1) + 0.5).coords[0] - 999999999.5)
        < 1.0e-6
    )


def test_strict_domain() raises:
    with assert_raises():
        _ = PolylineIndex([])
    with assert_raises():
        _ = PolylineIndex([P(0, 0), P(Int.min, 1)])
    var path = PolylineIndex([P(0, 0), P(0, 7)])
    for d in [
        inf[.float64](),
        -inf[.float64](),
        nan[.float64](),
        nextafter(Float64(0), Float64(-1)),
        nextafter(Float64(7), Float64(8)),
    ]:
        with assert_raises():
            _ = path.point_at(d)
    for i in [Int.min, -1, 2, Int.max]:
        with assert_raises():
            _ = path.prefix_length(i)


def test_hidden_positive_interval_is_rejected() raises:
    var stop = _Sum(Float64(1 << 54), 0)
    assert_equal(_advance(stop, 0).main, stop.main)
    with assert_raises():
        _ = _advance(stop, 1)
    assert_true(_advance(stop, 16).main > stop.main)


def test_compact_snapshot() raises:
    var values = List[P](capacity=65537)
    values.append(P(1, 2))
    values.append(P(4, 2))
    values.append(P(4, 6))
    var path = PolylineIndex(values)
    values.clear()
    assert_equal(path.total_length(), Float64(7))
    assert_true(path._points.capacity() <= 8)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
