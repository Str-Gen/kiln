"""Transactional growth on borrowed coordinate and amount spans."""

from std.math import nan, inf
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    GrowingHistogram,
    GrowingIntegerAxis as I,
    GrowingRegularAxis as R,
    GrowingCategoryAxis as G,
    HistogramAccumulator,
    HistogramError as Failure,
    WeightedBins,
)


def test_offset_units_and_weights() raises:
    var xs = List[Int]()
    var weights = List[UInt64]()
    var values = List[Float64]()
    for i in range(320):
        var x = (i * 17 + i * i) % 71 - 33
        xs.append(x)
        values.append(Float64(x) * 0.1)
        weights.append(UInt64(i % 13))
    comptime for w in [1, 2, 4, 8, 16]:
        for start in range(1, 6):
            for n in [
                0,
                1,
                2,
                3,
                7,
                8,
                9,
                15,
                16,
                17,
                29,
                32,
                63,
                64,
                127,
                255,
                301,
            ]:
                var h = GrowingHistogram[I](I(0, 2), 100)
                var g = GrowingHistogram[R](R(0, 0.1, 2), 100)
                _ = h.fill(-2, 17)
                _ = g.fill(-0.2, 17)
                var scalar = h.copy()
                var other = g.copy()
                for j in range(start, start + n):
                    _ = scalar.fill(xs[j], weights[j])
                    _ = other.fill(values[j])
                var a = h.fill_all[w](
                    xs[start : start + n], weights[start : start + n]
                )
                var b = g.fill_all[w](values[start : start + n])
                assert_equal(a.prepended, -2 - scalar.axis().low())
                assert_equal(a.appended, scalar.axis().high() - 2)
                assert_equal(b.prepended, other.index(-0.2))
                assert_equal(b.appended, len(other) - 4 - b.prepended)
                assert_equal(len(h), len(scalar))
                assert_equal(len(g), len(other))
                for i in range(len(h)):
                    assert_equal(h.at(i), scalar.at(i))
                for i in range(len(g)):
                    assert_equal(g.at(i), other.at(i))
                    assert_equal(g.axis().edge(i), other.axis().edge(i))


def test_atomic_failures_and_first_error() raises:
    var x: List[Int] = [-1, -3, 2, 0, 1, 1, 2, 3, -4, -1, 0, Int.max]
    var amounts = List[UInt64](length=len(x), fill=1)
    comptime for w in [1, 2, 4, 8, 16]:
        var h = GrowingHistogram[I](I(0, 1), 16)
        _ = h.fill(0, UInt64.max)
        with assert_raises(error=Failure.length_mismatch):
            _ = h.fill_all[w](x, amounts[1:])
        with assert_raises(error=Failure.count_overflow):
            _ = h.fill_all[w](x, amounts)
        with assert_raises(error=Failure.count_overflow):
            _ = h.fill_all[w](x[:11])
        assert_equal(len(h), 1)
        assert_equal(h.at(0), UInt64.max)
        x[0] = Int.min
        with assert_raises(error=Failure.storage_bounds):
            _ = h.fill_all[w](x)
        x[0] = -1
        assert_equal(h.axis().low(), 0)
        var r = GrowingHistogram[R](R(0, 0.5, 1), 20)
        var v = List[Float64](length=66, fill=2.5)
        v[64] = nan[.float64]()
        with assert_raises(error=Failure.invalid_axis):
            _ = r.fill_all[w](v)
        assert_equal(len(r), 1)
        assert_equal(r.at(0), UInt64(0))


def test_labels_and_weight_rollback() raises:
    comptime A = G[String]
    var h = GrowingHistogram[A, WeightedBins](A(), 4)
    var x: List[String] = ["r", "a", "b", "a", "a", "b", "b", "d", "c"]
    var w: List[Float64] = [0, 1e16, 0.5, -1e16, 1, 0.25, 3, 4, 5]
    var s = h.fill_all[4](x[1:7], w[1:7])
    assert_equal(s.prepended, 0)
    assert_equal(s.appended, 2)
    assert_equal(h.axis().label(0), String("a"))
    assert_equal(h.at(0).sum_weights, 1.0)
    assert_equal(h.at(1).sum_weights, 3.75)
    with assert_raises(error=Failure.storage_bounds):
        _ = h.fill_all[8](x)
    w[7] = inf[.float64]()
    with assert_raises(error=Failure.invalid_weight):
        _ = h.fill_all[1](x, w)
    assert_equal(len(h), 2)
    assert_equal(h.at(1).sum_weights, 3.75)
    assert_equal(h.index("r"), 2)


struct Last(HistogramAccumulator):
    comptime Input = Int
    comptime Cell = Int
    comptime Output = Int

    @staticmethod
    def empty() -> Int:
        return 0

    @staticmethod
    def unit() -> Int:
        return 1

    @staticmethod
    def add(a: Int, b: Int) raises Failure -> Int:
        return b if b else a

    @staticmethod
    def merge(a: Int, b: Int) raises Failure -> Int:
        return b if b else a

    @staticmethod
    def result(a: Int) -> Int:
        return a


def test_ordered_custom_policy() raises:
    var x = List[Int]()
    var v = List[Int]()
    for i in range(130):
        x.append((i * 3) % 11 - 6)
        v.append(i)
    comptime for w in [1, 2, 4, 8, 16]:
        var h = GrowingHistogram[I, Last](I(0, 1), 11)
        var s = h.fill_all[w](x, v)
        assert_equal(s.prepended, 6)
        assert_equal(s.appended, 4)
        for i in range(119, 130):
            assert_equal(h.at(h.index(x[i])), i)


def test_extreme_valid_and_repeated_lanes() raises:
    for low in [Int.min, Int.max - 10]:
        var x = List[Int]()
        for j in range(69):
            x.append(low + j % 10)
        comptime for w in [1, 2, 4, 8, 16]:
            var h = GrowingHistogram[I](I(low + 2, low + 4), 10)
            var growth = h.fill_all[w](x)
            assert_equal(growth.prepended, 2)
            assert_equal(growth.appended, 6)
            for i in range(len(h)):
                assert_equal(h.at(i), UInt64(7 if i < 9 else 6))
    var v = List[Float64](length=67, fill=1.1e308)
    v[3] = -8e307
    v[34] = 0
    comptime for w in [1, 2, 4, 8, 16]:
        var h = GrowingHistogram[R](R(-1e308, 8e307, 3), 3)
        _ = h.fill_all[w](v)
        assert_equal(h.at(0), UInt64(1))
        assert_equal(h.at(1), UInt64(1))
        assert_equal(h.at(2), UInt64(65))


def test_repeated_relocations_and_single_bin_overflow() raises:
    comptime for w in [1, 2, 4, 8, 16]:
        var h = GrowingHistogram[I](I(0, 1), 512)
        var oracle = h.copy()
        for k in range(1, 63):
            _ = h.fill(-2 * k)
            _ = oracle.fill(-2 * k)
            var lo = h.axis().low()
            var hi = h.axis().high()
            var keys = List[Int](length=35, fill=k)
            keys[1] = -3 * k
            keys[5] = k if k % 2 else k * 4
            keys[32] = 2 * k
            for x in keys:
                _ = oracle.fill(x)
            var growth = h.fill_all[w](keys)
            assert_equal(growth.prepended, lo - oracle.axis().low())
            assert_equal(growth.appended, oracle.axis().high() - hi)
            assert_equal(len(h), len(oracle))
            for j in range(len(h)):
                assert_equal(h.at(j), oracle.at(j))
        var repeated = List[Int](length=32, fill=5)
        var t = GrowingHistogram[I](I(5, 6), 10)
        _ = t.fill(5, UInt64.max - 31)
        with assert_raises(error=Failure.count_overflow):
            _ = t.fill_all[w](repeated)
        assert_equal(t.at(0), UInt64.max - 31)
        _ = t.fill_all[w](repeated[:31])
        assert_equal(t.at(0), UInt64.max)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
