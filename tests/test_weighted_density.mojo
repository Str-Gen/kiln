from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan
from datastructures import StreamingDensity, StatisticsError


def test_weight_scaling_and_ignored_observations() raises:
    var a = StreamingDensity(3, 2)
    var b = StreamingDensity(3, 2)
    for k in range(1, 6):
        a.update(1000, 0)
        a.update(Float64(k), Float64(k))
        b.update(Float64(k), Float64(k) * 0.25)
    var weights: List[Int] = [0, 1, 2, 12]
    for i in range(4):
        var left, p = a.bin(i)
        var x, q = b.bin(i)
        assert_equal(left, x)
        assert_equal(p, Float64(weights[i]) / 15)
        assert_equal(p, q)
    assert_equal(a.total_weight(), 15.0)
    assert_equal(a.count(), 5)


def _check[w: Int]() raises:
    comptime V = SIMD[DType.float64, w]
    var h = StreamingDensity[w](17, 11)
    var columns = List[StreamingDensity[1]]()
    for _ in range(w):
        columns.append(StreamingDensity(17, 11))
    for k in range(523):
        var row = V(0)
        var weight = Float64(k % 7) / 8
        for j in range(w):
            row[j] = Float64(((k + 1) * (j + 23)) % 89)
            columns[j].update(row[j], weight)
        h.update(row, weight)
        if h.ready() and k % 7 == 0:
            var total = V(0)
            for i in range(len(h)):
                var x, p = h.bin(i)
                total += p
                for j in range(w):
                    var y, q = columns[j].bin(i)
                    assert_equal(x[j], y)
                    assert_equal(p[j], q)
            assert_true(abs(total - 1).lt(1e-14).reduce_and())


def test_column_agreement() raises:
    comptime for w in [2, 4, 8]:
        _check[w]()


def test_bad_row_and_mass_overflow_rollback() raises:
    comptime V = SIMD[DType.float64, 2]
    var h = StreamingDensity[2](2, 3)
    with assert_raises(error=StatisticsError.invalid_weight):
        h.update(V(0), -1)
    with assert_raises(error=StatisticsError.nonfinite_input):
        h.update(V(1, nan[DType.float64]()), 0)
    with assert_raises(error=StatisticsError.nonfinite_input):
        h.update(V(1), nan[DType.float64]())
    h.update(V(1), 5e307)
    h.update(V(4), 5e307)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        h.update(V(2), 1e308)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        h.update(V(2), 1e-80)
    assert_equal(h.count(), 2)
    assert_equal(h.total_weight(), 1e308)
    var _, p = h.bin(1)
    assert_true(p.eq(0.5).reduce_and())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
