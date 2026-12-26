from polyline_model import path, distance2
from std.collections import ImmSpan
from std.math import nan, inf, nextafter, sqrt, abs
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import IntPoint, densify_polyline


def test_repeats_and_divisible_lengths() raises:
    comptime P = IntPoint
    var line: List[P] = [P(1, 0), P(4, 4), P(4, 4), P(4, 9)]
    var expanded = densify_polyline(line, 5, max_points=6)
    assert_equal(len(expanded), 6)
    assert_equal(expanded[1].coords, [2.5, 2.0])
    assert_equal(expanded[2].coords, [4.0, 4.0])
    assert_equal(expanded[3].coords, [4.0, 4.0])
    assert_equal(expanded[4].coords, [4.0, 6.5])
    assert_equal(
        len(densify_polyline(line, nextafter(Float64(5), Float64(6)))), 4
    )
    line[0].x = 0
    assert_equal(expanded[0].coords, [1.0, 0.0])
    assert_equal(len(densify_polyline(ImmSpan(line)[:1], 0.1)), 1)
    assert_equal(len(densify_polyline(ImmSpan(line)[:0], 1, max_points=0)), 0)


def test_preflight() raises:
    var points = [IntPoint(0, 0), IntPoint(3, 4), IntPoint(0, 1)]
    for limit in [
        Float64(-1),
        0,
        nan[.float64](),
        inf[.float64](),
        1e-300,
        1e-18,
    ]:
        with assert_raises():
            _ = densify_polyline(points, limit)
    for count in [-1, 0, 1, 2, 3]:
        with assert_raises():
            _ = densify_polyline(points, 5, max_points=count)
    points[2].x = Int.min
    with assert_raises():
        _ = densify_polyline(points, 2)


def test_interpolation_and_output_limit() raises:
    for seed in range(31):
        var input = path(1 + seed % 19, seed)
        var points = ImmSpan(input)[1 : len(input) - 1]
        for limit in [1, 3, 8, 17, 100]:
            var result = densify_polyline(points, Float64(limit))
            var pos = 0
            for i in range(len(points)):
                ref a = points[i]
                assert_equal(result[pos].coords, [Float64(a.x), Float64(a.y)])
                if i + 1 == len(points):
                    break
                ref b = points[i + 1]
                var pieces = 1
                while (pieces * limit) ** 2 <= distance2(a, b):
                    pieces += 1
                for j in range(1, pieces):
                    var x = Float64((pieces - j) * a.x + j * b.x) / Float64(
                        pieces
                    )
                    var y = Float64((pieces - j) * a.y + j * b.y) / Float64(
                        pieces
                    )
                    assert_true(abs(result[pos + j].coords[0] - x) <= 1e-12)
                    assert_true(abs(result[pos + j].coords[1] - y) <= 1e-12)
                pos += pieces
            assert_equal(len(result), pos + 1)
            assert_equal(
                len(
                    densify_polyline(points, Float64(limit), max_points=pos + 1)
                ),
                pos + 1,
            )
            with assert_raises():
                _ = densify_polyline(points, Float64(limit), max_points=pos)
            for i in range(1, len(result)):
                ref p = result[i].coords
                ref q = result[i - 1].coords
                assert_true(
                    (p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2
                    <= Float64(limit * limit) + 1e-11
                )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
