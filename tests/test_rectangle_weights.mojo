from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import WeightedPoint, IntRect, rectangle_weights, Fenwick2D

comptime P = WeightedPoint
comptime R = IntRect
comptime Wide = SIMD[DType.int128, 1]


def _check(points: List[P], queries: List[R]) raises:
    var expected = List[Int64]()
    for q in queries:
        var total = Wide(0)
        for p in points:
            if q.left <= p.x < q.right and q.bottom <= p.y < q.top:
                total += Wide(p.weight)
        expected.append(Int64(total))
    assert_equal(rectangle_weights(points, queries), expected)


def test_all_boundaries_duplicates_and_empty_intervals() raises:
    var queries = List[R]()
    for left in range(-3, 4):
        for right in range(left, 4):
            for bottom in range(-3, 4):
                for top in range(bottom, 4):
                    queries.append(R(left, bottom, right, top))
    _check([], queries)
    var points = List[P]()
    for x in range(-2, 3):
        for y in range(-2, 3):
            _check([P(x, y, 1)], queries)
            points.append(P(x, y, Int64(x * 3 - y)))
            points.append(P(x, y, 1))
            points.append(P(x, y, -4))
    _check(points, queries)
    points.reverse()
    queries.reverse()
    _check(points, queries)
    _check(points, [])


def test_independent_sweep_against_scans_and_dense_grid() raises:
    var seed = UInt64(7401)
    var data = List[P]()
    var grid = Fenwick2D(35, 51)
    for i in range(3073):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var x = Int(seed >> 32) % 35
        var y = Int(seed >> 16) % 51
        var amount = Int64(seed % 129) - 64
        data.append(P(x - 17, y - 25, amount))
        grid.add(x, y, amount)
    var queries = List[R]()
    var sums = List[Int64]()
    for _ in range(1537):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var a = Int(seed >> 32) % 36
        var b = Int(seed >> 17) % 36
        var c = Int(seed >> 24) % 52
        var d = Int(seed & 0xFFFF) % 52
        queries.append(
            R(min(a, b) - 17, min(c, d) - 25, max(a, b) - 17, max(c, d) - 25)
        )
        sums.append(
            grid.rectangle_sum(min(a, b), min(c, d), max(a, b), max(c, d))
        )
    _check(data, queries)
    assert_equal(rectangle_weights(data, queries), sums)


def test_extreme_coordinates_and_wide_cancellation() raises:
    var low = Int.min
    var high = Int.max
    var m = Int64.max
    var data: List[P] = [
        P(low, low, m),
        P(low, low, m),
        P(low, 0, -m),
        P(0, low, -m),
        P(0, 0, Int64.min),
        P(high, 0, 7),
        P(0, high, 9),
    ]
    var full = R(low, low, high, high)
    _check(
        data,
        [
            full.copy(),
            R(0, 0, high, high),
            R(low, 1, high, high),
            R(low, low, 0, high),
            R(low, low, high, 0),
            R(high, low, high, high),
        ],
    )
    with assert_raises():
        _ = rectangle_weights(data, [full.copy(), R(low, low, 0, 0)])
    with assert_raises():
        _ = rectangle_weights(data, [R(0, low, high, high)])
    with assert_raises():
        _ = rectangle_weights([P(0, 0, Int64.min), P(0, 0, -1)], [full.copy()])
    assert_equal(rectangle_weights(data, [full.copy()]), [Int64.min])
    var cancel: List[P] = [P(-1, 1, m), P(-1, 1, m), P(0, 1, 9), P(0, 1, -7)]
    assert_equal(rectangle_weights(cancel, [R(0, 1, 1, 2)]), [Int64(2)])


def test_ownership_invalid_and_repeated_queries() raises:
    var values: List[P] = [P(3, 5, 7), P(2, 5, -2), P(4, 5, 1)]
    var q = R(2, 5, 4, 6)
    var qs: List[R] = [q.copy(), q.copy(), R(2, 5, 4, 5)]
    for bad in [R(1, 0, 0, 1), R(0, 2, 1, -1)]:
        with assert_raises():
            _ = rectangle_weights(values, [q.copy(), bad.copy()])
        with assert_raises():
            _ = rectangle_weights([], [bad.copy()])
    var result = rectangle_weights(values, qs)
    assert_equal(values[0].x, 3)
    assert_equal(qs[2].top, 5)
    values.clear()
    qs.clear()
    assert_equal(result, [Int64(5), 5, 0])
    var same = List[P](length=65537, fill=P(2, 5, 1))
    assert_equal(
        rectangle_weights(same, [q.copy(), q.copy()]), [Int64(65537), 65537]
    )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
