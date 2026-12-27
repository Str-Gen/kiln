from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, isfinite
from datastructures import WeightedPSquareQuantiles, StatisticsError


def test_independent_sorted_weighted_ranks() raises:
    var p: List[Float64] = [0.1, 0.25, 0.5, 0.75, 0.9]
    var q = WeightedPSquareQuantiles(p)
    var sample = List[Int]()
    var s = UInt64(20261227)
    for _ in range(10001):
        s = s * 6364136223846793005 + 1442695040888963407
        var x = Int(s >> 41)
        var w = Int(1 + s % 3)
        q.update(Float64(x), Float64(w))
        for _ in range(w):
            sample.append(x)
        if q.ready():
            for j in range(1, len(q)):
                assert_true(q.estimate(j - 1) <= q.estimate(j))
    sort(sample)
    for i in range(len(p)):
        var at = 0
        while at < len(sample) and Float64(sample[at]) <= q.estimate(i):
            at += 1
        assert_true(abs(Float64(at) / Float64(len(sample)) - p[i]) < 0.015)
    assert_equal(q.total_weight(), Float64(len(sample)))


def test_same_weighted_heights_keep_input_order() raises:
    var p: List[Float64] = [0.25, 0.75]
    var a = WeightedPSquareQuantiles(p)
    for i in range(1, 8):
        a.update(4, Float64(i) / 2)
    assert_equal(a.count(), 7)
    for i in range(7):
        assert_equal(a._core._position[i], Float64((i + 1) * (i + 2)) / 4)
    for _ in range(200):
        a.update(4, 0.5)
    assert_equal(a.estimate(), 4.0)
    assert_equal(a.estimate(1), 4.0)


def _columns[w: Int]() raises:
    comptime V = SIMD[DType.float64, w]
    var ps: List[Float64] = [0.25, 0.5, 0.875]
    var a = WeightedPSquareQuantiles[w](ps)
    var scalar = List[WeightedPSquareQuantiles[1]](capacity=w)
    for _ in range(w):
        scalar.append(WeightedPSquareQuantiles(ps))
    for k in range(1009):
        var x = V(0)
        var weight = Float64(k % 4 + 1) * 0.5
        comptime for j in range(w):
            x[j] = Float64(((k + 1) * (j + 17)) % 83)
            scalar[j].update(x[j], weight)
        a.update(x, weight)
        if a.ready():
            for i in range(3):
                var v = a.estimate(i)
                for j in range(w):
                    assert_equal(v[j], scalar[j].estimate(i))
            var last = 2 * len(a) + 2
            for i in range(1, last + 1):
                assert_true(
                    a._core._position[i]
                    .gt(a._core._position[i - 1])
                    .reduce_and()
                )
                assert_true(
                    a._core._height[i].ge(a._core._height[i - 1]).reduce_and()
                )
    var bad = V(1)
    bad[w - 1] = nan[.float64]()
    with assert_raises(error=StatisticsError.nonfinite_input):
        a.update(bad, 1)
    assert_equal(a.count(), 1009)


def test_independent_columns() raises:
    comptime for w in [2, 4, 8]:
        _columns[w]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
