from polyline_model import path, distance2
from std.collections import ImmSpan
from std.math import sqrt
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    IntPoint,
    directed_hausdorff_distance,
    discrete_hausdorff_distance,
)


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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
