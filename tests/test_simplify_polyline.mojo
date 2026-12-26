from std.collections import ImmSpan
from std.math import nan, inf, nextafter, sqrt
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    IntPoint,
    EuclideanDeviation,
    SegmentDeviation,
    simplify_polyline,
    project_to_segment,
)


# A vertical offset policy for the increasing abscissae in the example.
struct Vertical(SegmentDeviation):
    comptime Score = Float64

    @staticmethod
    def limit(a: IntPoint, b: IntPoint, tolerance: Float64) raises -> Float64:
        if b.x <= a.x:
            raise Error("points must advance")
        return tolerance

    @staticmethod
    def score(p: IntPoint, a: IntPoint, b: IntPoint) raises -> Float64:
        return abs(
            Float64(p.y - a.y)
            - Float64(p.x - a.x) * Float64(b.y - a.y) / Float64(b.x - a.x)
        )


def test_split_policy_and_ties() raises:
    comptime P = IntPoint
    var line: List[P] = [P(0, 0), P(1, 2), P(2, 2), P(3, 0)]
    assert_equal(simplify_polyline(line, 1.0), [0, 1, 3])
    assert_equal(simplify_polyline(line, 2.0), [0, 3])
    assert_equal(
        simplify_polyline(line, nextafter(Float64(2), Float64(0))), [0, 1, 3]
    )
    var incline: List[P] = [P(0, 0), P(1, 2), P(3, 3)]
    assert_equal(simplify_polyline(incline, 0.75), [0, 2])
    assert_equal(simplify_polyline[Vertical](incline, 0.75), [0, 1, 2])
    incline.reverse()
    with assert_raises():
        _ = simplify_polyline[Vertical](incline, 1)


def test_shapes() raises:
    comptime P = IntPoint
    var p: List[P] = [P(0, 0), P(0, 0), P(0, 0)]
    assert_equal(simplify_polyline(ImmSpan(p)[:0], 0), List[Int]())
    assert_equal(simplify_polyline(ImmSpan(p)[:1], 0), [0])
    assert_equal(simplify_polyline(ImmSpan(p)[:2], 0), [0, 1])
    assert_equal(simplify_polyline(p, 0), [0, 2])
    for t in [Float64(-1), nan[.float64](), inf[.float64]()]:
        with assert_raises():
            _ = simplify_polyline(p, t)
    p[1].y = 1000000001
    with assert_raises():
        _ = simplify_polyline(p, 1e100)


def _reference(
    p: List[IntPoint], lo: Int, hi: Int, tolerance: Float64, mut ids: List[Int]
) raises:
    var far = -1
    var best = tolerance * tolerance
    for i in range(lo + 1, hi):
        var projection = project_to_segment(p[i], p[lo], p[hi])
        var score = Float64(projection.squared_numerator) / Float64(
            projection.squared_denominator
        )
        if score > best:
            best = score
            far = i
    if far < 0:
        ids.append(lo)
    else:
        _reference(p, lo, far, tolerance, ids)
        _reference(p, far, hi, tolerance, ids)


def test_recursive_projection_model() raises:
    for seed in range(128):
        var line = List[IntPoint]()
        for i in range(2 + seed % 19):
            line.append(
                IntPoint(
                    (seed * i + 37 * i * i) % 17 - 8,
                    (13 * seed + i * i * 7) % 23 - 11,
                )
            )
        for tolerance in [Float64(0), 0.75, 1, 2.25, 4, 10]:
            var model = List[Int]()
            _reference(line, 0, len(line) - 1, tolerance, model)
            model.append(len(line) - 1)
            var actual = simplify_polyline(line, tolerance)
            assert_equal(actual, model)
            for i in range(1, len(actual)):
                var l = actual[i - 1]
                var r = actual[i]
                for j in range(l + 1, r):
                    var projection = project_to_segment(
                        line[j], line[l], line[r]
                    )
                    assert_true(
                        Float64(projection.squared_numerator)
                        <= tolerance
                        * tolerance
                        * Float64(projection.squared_denominator)
                    )


def test_exact_threshold_and_extremes() raises:
    comptime P = IntPoint
    comptime n = 1000000000
    var line: List[P] = [P(-n, -n), P(0, 1), P(n, n)]
    var high = sqrt(Float64(0.5))
    var low = nextafter(high, Float64(0))
    assert_equal(simplify_polyline(line, high), [0, 2])
    assert_equal(simplify_polyline(line, low), [0, 1, 2])
    line = [P(-n, -n), P(n, n), P(-n, -n)]
    assert_equal(simplify_polyline(line, 2.8e9), [0, 1, 2])
    assert_equal(simplify_polyline(line, 2.9e9), [0, 2])
    assert_equal(simplify_polyline(line, Float64.max_finite), [0, 2])
    line = [P(0, 0), P(1, 1), P(n, n - 1)]
    assert_equal(simplify_polyline(line, 1e-10), [0, 1, 2])
    assert_equal(simplify_polyline(line, 7e-10), [0, 1, 2])
    assert_equal(simplify_polyline(line, 8e-10), [0, 2])
    line = [P(0, 0), P(3, 4), P(1, 1)]
    assert_equal(simplify_polyline(line, 3.5), [0, 1, 2])
    assert_equal(simplify_polyline(line, 4), [0, 2])


def test_iterative_unbalanced_splits() raises:
    var line = List[IntPoint]()
    for i in range(1025):
        line.append(IntPoint(i, i % 2))
    var ids = simplify_polyline(line, 0.25)
    assert_equal(len(ids), len(line))
    for i in range(len(ids)):
        assert_equal(ids[i], i)


def test_exact_equal_scores_and_straight_line() raises:
    comptime P = IntPoint
    comptime M = EuclideanDeviation
    var line = [P(805, 514), P(1195, 681), P(1647, 848), P(2161, 1015)]
    var score = M.score(line[1], line[0], line[3])
    assert_equal(score, M.score(line[2], line[0], line[3]))
    assert_true(score > M.limit(line[0], line[3], 13.125))
    assert_equal(simplify_polyline(line, 13.125), [0, 1, 3])
    with assert_raises():
        _ = M.score(P(Int.max, 0), line[0], line[3])
    with assert_raises():
        _ = M.limit(line[0], line[3], -1)
    var straight = List[P]()
    for i in range(128):
        straight.append(P(3 * i, 4 * i))
    assert_equal(simplify_polyline(straight, 0), [0, 127])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
