from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.math import nan, inf, nextafter
from datastructures import StreamingDensity, StatisticsError


def test_replay_boundaries_and_reset() raises:
    var h = StreamingDensity(5, 4)
    for x in [1, 3, 4, 0]:
        h.update(Float64(x))
    assert_true(not h.ready())
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = h.bin(0)
    h.update(2)
    assert_true(h.ready())
    for i in range(6):
        var edge, mass = h.bin(i)
        assert_equal(edge, Float64(i - 1))
        assert_equal(mass, 0.0 if i == 0 else 0.2)
    for x in [-7, 9, 4, 0, 1]:
        h.update(Float64(x))
    var counts: List[Int] = [1, 2, 2, 1, 1, 3]
    for i in range(len(h)):
        var left, p = h.bin(i)
        assert_equal(left, Float64(i - 1))
        assert_equal(p, Float64(counts[i]) / 10)
    var copy = h.copy()
    h.reset()
    assert_equal(h.count(), 0)
    assert_true(not h.ready())
    assert_equal(copy.count(), 10)
    for i in range(5):
        h.update(Float64(4 * i))
    var a, _ = h.bin(5)
    assert_equal(a, 16.0)


def test_constant_threshold_and_one_cell() raises:
    var h = StreamingDensity(1, 1)
    h.update(4)
    h.update(3)
    h.update(5)
    for i in range(3):
        var left, mass = h.bin(i)
        assert_equal(left, 4.0)
        assert_equal(mass, Float64(1 + i // 2) / 3 if i != 1 else 0.0)


def test_invalid_input_and_retry_calibration() raises:
    for size in [-1, 0, Int.max]:
        with assert_raises(error=StatisticsError.invalid_window):
            _ = StreamingDensity(size, 2)
        with assert_raises(error=StatisticsError.invalid_window):
            _ = StreamingDensity(2, size)
    var h = StreamingDensity(2, 2)
    for x in [nan[DType.float64](), inf[DType.float64]()]:
        with assert_raises(error=StatisticsError.nonfinite_input):
            h.update(x)
    h.update(1e308)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        h.update(-1e308)
    assert_equal(h.count(), 1)
    assert_equal(h.total_weight(), 1.0)
    h.update(1.2e308)
    for i in [-1, 4]:
        with assert_raises(error=StatisticsError.invalid_window):
            _ = h.bin(i)
    assert_equal(h.count(), 2)


def test_exact_edges_subnormals_and_outliers() raises:
    for scale in [Float64(1), Float64(1e-310), Float64(1e307)]:
        var h = StreamingDensity(2, 7)
        var values: List[Float64] = [0, scale]
        h.update(0)
        h.update(scale)
        for i in range(1, len(h)):
            var edge, _ = h.bin(i)
            for x in [
                edge,
                nextafter(edge, Float64(-1.7e308)),
                nextafter(edge, Float64(1.7e308)),
            ]:
                values.append(x)
                h.update(x)
        for x in [Float64(-1.7e308), Float64(1.7e308)]:
            values.append(x)
            h.update(x)
        var out = List[Int](length=len(h), fill=0)
        for x in values:
            var idx = 0
            for i in range(1, len(h)):
                var edge, _ = h.bin(i)
                idx += Int(x >= edge)
            out[idx] += 1
        for i in range(len(h)):
            var _, mass = h.bin(i)
            assert_equal(mass, Float64(out[i]) / Float64(len(values)))


def test_nonconstant_collapsed_grid_rolls_back() raises:
    var h = StreamingDensity(2, 8)
    h.update(1)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        h.update(nextafter(Float64(1), Float64(2)))
    assert_equal(h.count(), 1)
    h.update(3)
    assert_true(h.ready())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
