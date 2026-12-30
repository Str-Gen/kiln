from polyline_model import path, distance2
from std.collections import ImmSpan
from std.math import sqrt
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    IntPoint,
    directed_hausdorff_distance,
    discrete_hausdorff_distance,
)
from datastructures.polyline_distance import _Targets


def test_asymmetric_and_ties() raises:
    comptime P = IntPoint
    var a: List[P] = [P(0, 0), P(4, 0), P(0, 0)]
    var b: List[P] = [P(2, 0), P(2, 0), P(2, 3)]
    var forward = directed_hausdorff_distance[2](a, b)
    assert_equal(forward.squared, 4)
    assert_equal(forward.first_index, 0)
    assert_equal(forward.second_index, 0)
    assert_true(not forward.from_second)
    var both = discrete_hausdorff_distance[4](a, b)
    assert_equal(both.distance(), sqrt(Float64(13)))
    assert_equal(both.first_index, 0)
    assert_equal(both.second_index, 2)
    assert_true(both.from_second)
    var same = discrete_hausdorff_distance(a, a)
    assert_equal(same.squared, 0)
    assert_true(not same.from_second)
    with assert_raises():
        _ = directed_hausdorff_distance(ImmSpan(a)[:0], b)
    b[2].x = Int.min
    with assert_raises():
        _ = discrete_hausdorff_distance[8](a, b)


def _scan(
    a: ImmSpan[IntPoint, _], b: ImmSpan[IntPoint, _]
) -> Tuple[Int, Int, Int]:
    var best = -1
    var source = 0
    var target = 0
    for i in range(len(a)):
        var sorted = List[Tuple[Int, Int]]()
        for j in range(len(b)):
            sorted.append((distance2(a[i], b[j]), j))
        sort(sorted)
        if sorted[0][0] > best:
            best = sorted[0][0]
            source = i
            target = sorted[0][1]
    return best, source, target


def test_all_pairs_and_tails() raises:
    for n in [1, 3, 8, 13, 16, 19, 33]:
        for m in range(1, 38):
            var x = path(n, m * 3)
            var y = path(m, n * 2)
            var a = ImmSpan(x)[1 : len(x) - 1]
            var b = ImmSpan(y)[1 : len(y) - 1]
            var (d, i, j) = _scan(a, b)
            var (e, k, l) = _scan(b, a)
            comptime for w in [1, 2, 4, 8, 16]:
                var one = directed_hausdorff_distance[w](a, b)
                var two = discrete_hausdorff_distance[w](a, b)
                assert_equal(one.squared, d)
                assert_equal(one.first_index, i)
                assert_equal(one.second_index, j)
                assert_equal(two.squared, max(d, e))
                assert_equal(two.first_index, l if e > d else i)
                assert_equal(two.second_index, k if e > d else j)
                assert_equal(two.from_second, e > d)


def test_integer_order_past_binary64_precision() raises:
    comptime P = IntPoint
    var a = [P(0, 0)]
    var b = [P(1000000000, 1), P(1000000000, 0)]
    var closest = directed_hausdorff_distance[2](a, b)
    assert_equal(closest.second_index, 1)
    var furthest = discrete_hausdorff_distance[2](a, b)
    assert_equal(furthest.second_index, 0)
    assert_equal(furthest.squared, 1000000000000000001)
    var x = [P(-1000000000, -1000000000)]
    var y = [P(1000000000, 1000000000)]
    assert_equal(discrete_hausdorff_distance(x, y).squared, 8000000000000000000)


def _cloud(n: Int, shape: Int, seed: Int) -> List[IntPoint]:
    var p = List[IntPoint]()
    var s = UInt64(17 * seed + shape)
    for i in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        var x = Int((s >> 33) % 2000) - 1000
        var y = Int((s >> 11) % 2000) - 1000
        if shape == 0:
            p.append(IntPoint(x, y))
        elif shape == 1:
            # Many ties and copies.
            p.append(IntPoint(x % 5, y % 7))
        elif shape == 2:
            p.append(IntPoint(n - i, x % 9))
        elif shape == 3:
            p.append(IntPoint(1000000 * x, -1000000 * x))
        else:
            p.append(IntPoint(12, -5) if i % 2 else IntPoint(-5, 12))
    return p^


def _model(a: List[IntPoint], b: List[IntPoint]) -> Tuple[Int, Int, Int]:
    var best = (-1, 0, 0)
    for i in range(len(a)):
        var near = Int.max
        var at = 0
        for j in range(len(b)):
            var d = distance2(a[i], b[j])
            if d < near:
                near = d
                at = j
        if near > best[0]:
            best = (near, i, at)
    return best


def test_indexed_targets_against_all_pairs() raises:
    var sizes = [1, 15, 16, 17, 33, 257, 700]
    for shape in range(25):
        for n in [3, 300, 900]:
            for m in sizes:
                var a = _cloud(n, shape % 5, n + m)
                var b = _cloud(m, shape // 5, n * m)
                var (d, i, j) = _model(a, b)
                var one = directed_hausdorff_distance[4](a, b)
                assert_equal(one.squared, d)
                assert_equal(one.first_index, i)
                assert_equal(one.second_index, j)
                var (e, k, l) = _model(b, a)
                var two = discrete_hausdorff_distance(a, b)
                assert_equal(two.squared, max(d, e))
                assert_equal(two.from_second, e > d)
                assert_equal(two.first_index, l if e > d else i)
                assert_equal(two.second_index, k if e > d else j)


def test_index_queries_and_early_stop() raises:
    for m in [1, 2, 16, 17, 31, 32, 33, 64, 65, 200]:
        for shape in range(5):
            var b = _cloud(m, shape, m)
            var index = _Targets(b)
            for p in _cloud(40, 1 + shape % 3, 3):
                var expected = _model([p.copy()], b)[0]
                assert_equal(index.nearest[1](p, -1), expected)
                assert_equal(index.nearest[8](p, -1), expected)
                var enough = index.nearest[8](p, 2 * expected)
                assert_true(expected <= enough and enough <= 2 * expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
