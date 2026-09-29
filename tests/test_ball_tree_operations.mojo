"""Public-operation contract tests with synthetic records and integer rank models."""
from std.collections import Array
from std.memory import bitcast
from std.testing import assert_equal, assert_true, assert_raises, TestSuite
from datastructures.ball_tree import (
    _distance,
    BallTree,
    Point,
    Hit,
    distance,
    _INF,
    _MAX_FINITE,
)
from ball_tree_oracle import reference_distance


def expected_ids(points: List[Int], query: Int) -> List[Int]:
    # An integer squared-distance selection model, independent of floating norm
    # implementation, tree partitioning, bounds, and result insertion.
    var ids = List[Int]()
    var used = List[Bool](length=len(points), fill=False)
    for _ in range(len(points)):
        var best = -1
        var score = Int(0)
        for i in range(len(points)):
            if used[i]:
                continue
            var delta = points[i] - query
            var candidate = delta * delta
            if best < 0 or candidate < score:
                best = i
                score = candidate
        ids.append(best)
        used[best] = True
    return ids^


def axis_operations[D: Int, C: Int]() raises:
    var positions: List[Int] = [16, -16, 8, -8, 4, -4, 2, -2, 1, -1, 0, 4, 0]
    var points = List[Point[D]]()
    for position in positions:
        var coords = Array[Float64, D](fill=0)
        coords[D - 1] = Float64(position)
        points.append(Point[D](coords^))
    var tree = BallTree[D, C](points)
    assert_equal(len(tree), len(positions))
    # Every k, every integer query in the interval, every integer radius.
    # Radii ending in .5 avoid the intentionally upward-rounded boundary.
    for q in range(-18, 19):
        var coords = Array[Float64, D](fill=0)
        coords[D - 1] = Float64(q)
        var query = Point[D](coords^)
        var order = expected_ids(positions, q)
        assert_equal(tree.nearest(query).id, order[0])
        for k in range(len(points) + 3):
            var hits = tree.knn(query, k)
            assert_equal(len(hits), min(k, len(points)))
            for i in range(len(hits)):
                assert_equal(hits[i].id, order[i])
                assert_equal(
                    hits[i].distance,
                    reference_distance(query, points[order[i]]),
                )
        for r in range(36):
            var hits = tree.within_radius(query, Float64(r) + 0.5)
            var count = 0
            for id in order:
                var delta = positions[id] - q
                if delta * delta <= r * r:
                    assert_true(count < len(hits))
                    assert_equal(hits[count].id, id)
                    count += 1
            assert_equal(len(hits), count)
        assert_equal(len(tree), len(points))


def test_len_nearest_all_k_and_radius() raises:
    axis_operations[1, 1]()
    axis_operations[2, 4]()
    axis_operations[5, 64]()


def test_empty_singleton_and_zero_radius() raises:
    var points = List[Point[3]]()
    var tree = BallTree[3](points)
    var query = Point[3]([0.0, 0.0, 0.0])
    assert_equal(len(tree), 0)
    assert_equal(len(tree.knn(query, 100)), 0)
    assert_equal(len(tree.within_radius(query, 0)), 0)
    with assert_raises():
        _ = tree.nearest(query)
    points.append(query.copy())
    tree = BallTree[3](points)
    assert_equal(len(tree), 1)
    assert_equal(tree.nearest(query).id, 0)
    assert_equal(tree.nearest(query).distance, 0)
    assert_equal(len(tree.knn(query, 0)), 0)
    assert_equal(len(tree.knn(query, 100)), 1)
    assert_equal(len(tree.within_radius(query, -0.0)), 1)
    points.append(query.copy())
    tree = BallTree[3](points)
    var hits = tree.within_radius(query, 0)
    assert_equal(len(hits), 2)
    assert_equal(hits[0].id, 0)
    assert_equal(hits[1].id, 1)


def test_invalid_inputs_on_populated_tree() raises:
    var query = Point[3]([0.0, 0.0, 0.0])
    var points = List[Point[3]]()
    points.append(query.copy())
    var tree = BallTree[3, 1](points)
    with assert_raises():
        _ = tree.knn(query, -1)
    for radius in [
        -1.0,
        _INF,
        -_INF,
        bitcast[DType.float64](UInt64(0x7FF8000000000001)),
    ]:
        with assert_raises():
            _ = tree.within_radius(query, radius)
    for value in [
        _INF,
        -_INF,
        bitcast[DType.float64](UInt64(0x7FF8000000000001)),
    ]:
        for axis in range(3):
            var invalid = query.copy()
            invalid.coords[axis] = value
            with assert_raises():
                _ = tree.nearest(invalid)
            with assert_raises():
                _ = tree.knn(invalid, 0)
            with assert_raises():
                _ = tree.knn(invalid, 1)
            with assert_raises():
                _ = tree.within_radius(invalid, 0)
            var bad_input = points.copy()
            bad_input.append(invalid^)
            with assert_raises():
                _ = BallTree[3, 1](bad_input)
    assert_equal(tree.nearest(query).id, 0)
    assert_equal(len(tree.within_radius(query, _MAX_FINITE)), 1)


def detached_results() raises -> List[Hit]:
    var points = List[Point[2]]()
    points.append(Point[2]([0.0, 0.0]))
    points.append(Point[2]([1.0, 0.0]))
    var tree = BallTree[2, 1](points)
    var copy = tree.copy()
    var moved = tree^
    points[0].coords[0] = 100
    points.clear()
    var query = Point[2]([0.0, 0.0])
    var hits = moved.knn(query, 2)
    hits[0].id = 999
    hits[0].distance = -1
    hits.clear()
    assert_equal(moved.nearest(query).id, 0)
    assert_equal(copy.nearest(query).id, 0)
    var result = copy.within_radius(query, 2)
    # Local trees and input are destroyed on return.
    return result^


def test_owned_results_copy_move_and_destruction() raises:
    for _ in range(128):
        var hits = detached_results()
        assert_equal(len(hits), 2)
        assert_equal(hits[0].id, 0)
        assert_equal(hits[0].distance, 0)
        assert_equal(hits[1].id, 1)
        assert_true(hits[1].distance >= 1 and hits[1].distance < 1.000000000001)


def test_analytic_multidimensional_enclosures() raises:
    # Exact integer Pythagorean triples, scaled by binary powers. Neither side
    # of the assertion is derived from the production norm formula.
    var triples: List[Int] = [3, 4, 5, 5, 12, 13, 8, 15, 17, 7, 24, 25]
    for exponent in [1, 100, 500, 1023, 1500, 2000]:
        var scale = bitcast[DType.float64](UInt64(exponent) << 52)
        for i in range(4):
            var x = Float64(triples[3 * i]) * scale
            var y = Float64(triples[3 * i + 1]) * scale
            var exact = Float64(triples[3 * i + 2]) * scale
            var origin = Point[3]([0.0, 0.0, 0.0])
            var point = Point[3]([x, y, 0.0])
            assert_true(_distance[3, False](origin, point) <= exact)
            assert_true(distance(origin, point) >= exact)
            # Exact translations and cancellation at nonzero origins.
            var translated_origin = Point[3]([32 * scale, -32 * scale, scale])
            var translated_point = Point[3](
                [32 * scale + x, -32 * scale + y, scale]
            )
            assert_true(
                _distance[3, False](translated_origin, translated_point)
                <= exact
            )
            assert_true(distance(translated_origin, translated_point) >= exact)


def test_public_distance_validation() raises:
    var zero = Point[2]([0.0, -0.0])
    var point = Point[2]([3.0, 4.0])
    assert_equal(distance(zero, zero), 0)
    assert_equal(distance(zero, point), reference_distance(zero, point))
    for value in [
        _INF,
        -_INF,
        bitcast[DType.float64](UInt64(0x7FF8000000000000)),
    ]:
        for axis in range(2):
            var invalid = zero.copy()
            invalid.coords[axis] = value
            with assert_raises():
                _ = distance(invalid, zero)
            with assert_raises():
                _ = distance(zero, invalid)
    assert_equal(
        distance(Point[2]([_MAX_FINITE, 0.0]), Point[2]([-_MAX_FINITE, 0.0])),
        _INF,
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
