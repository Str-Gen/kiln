from polyline_model import path, distance2
from std.collections import ImmSpan
from std.math import sqrt
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import IntPoint, discrete_frechet_distance


def test_traversal_order() raises:
    comptime P = IntPoint
    var a: List[P] = [P(0, 0), P(0, 0), P(5, 0)]
    var b: List[P] = [P(0, 0), P(3, 4), P(5, 0)]
    assert_equal(discrete_frechet_distance(a, b), sqrt(Float64(20)))
    assert_equal(discrete_frechet_distance(a, a), Float64(0))
    b.reverse()
    assert_equal(discrete_frechet_distance[4](b, a), Float64(5))
    with assert_raises():
        _ = discrete_frechet_distance(a, ImmSpan(b)[:0])
    a[0].x = Int.max
    with assert_raises():
        _ = discrete_frechet_distance[2](a, b)


def _walk(
    a: List[IntPoint], b: List[IntPoint], i: Int, j: Int, largest: Int
) -> Int:
    var cost = max(largest, distance2(a[i], b[j]))
    if i + 1 == len(a) and j + 1 == len(b):
        return cost
    var result = Int.max
    if i + 1 < len(a):
        result = min(result, _walk(a, b, i + 1, j, cost))
    if j + 1 < len(b):
        result = min(result, _walk(a, b, i, j + 1, cost))
    if i + 1 < len(a) and j + 1 < len(b):
        result = min(result, _walk(a, b, i + 1, j + 1, cost))
    return result


def test_all_short_walks() raises:
    for n in range(1, 5):
        for m in range(1, 5):
            for mask in range(1 << (n + m)):
                var a = List[IntPoint]()
                var b = List[IntPoint]()
                for i in range(n):
                    a.append(IntPoint(i, (mask >> i) & 1))
                for j in range(m):
                    b.append(IntPoint(j, 2 * ((mask >> (n + j)) & 1)))
                var expected = sqrt(Float64(_walk(a, b, 0, 0, 0)))
                assert_equal(discrete_frechet_distance(a, b), expected)
                assert_equal(discrete_frechet_distance[2](b, a), expected)


def test_full_table_and_tails() raises:
    for n in range(1, 37):
        var x = path(n, 3 * n)
        var a = ImmSpan(x)[1 : len(x) - 1]
        for m in [1, 2, 7, 8, 11, 16, 19, 32, 35]:
            var y = path(m, 17 + m)
            var b = ImmSpan(y)[1 : len(y) - 1]
            var table = List[Int](length=n * m, fill=0)
            for i in range(n):
                for j in range(m):
                    var here = i * m + j
                    var prev = 0
                    if i and j:
                        prev = min(
                            table[here - m],
                            table[here - 1],
                            table[here - m - 1],
                        )
                    elif i:
                        prev = table[here - m]
                    elif j:
                        prev = table[here - 1]
                    table[here] = max(prev, distance2(a[i], b[j]))
            var expected = sqrt(Float64(table[n * m - 1]))
            comptime for w in [1, 2, 4, 8, 16]:
                assert_equal(discrete_frechet_distance[w](a, b), expected)
                assert_equal(discrete_frechet_distance[w](b, a), expected)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
