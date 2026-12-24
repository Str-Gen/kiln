"""Recompute every window from scratch including spike expiry and explicit eviction."""

from std.math import inf, nan
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import RollingVariance, StatisticsError


def _check[
    width: Int
](s: RollingVariance[width], data: List[SIMD[.float64, width]]) raises:
    var n = len(data)
    assert_equal(len(s), n)
    assert_true(n <= s.capacity())
    if not n:
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = s.mean()
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = s.population_variance()
        return
    var u = SIMD[.float64, width](0)
    for x in data:
        u += x - data[0]
    u /= Float64(n)
    var sq = SIMD[.float64, width](0)
    for x in data:
        var d = (x - data[0]) - u
        sq += d * d
    for j in range(width):
        var mean = data[0][j] + u[j]
        assert_true(
            abs(s.mean()[j] - mean)
            <= 1e-14 * abs(data[0][j]) + 1e-12 * (1 + abs(u[j]))
        )
        assert_true(
            abs(s.population_variance()[j] * Float64(n) - sq[j])
            <= 5e-13 * sq[j]
        )
        if n > 1:
            assert_true(
                abs(s.sample_variance()[j] * Float64(n - 1) - sq[j])
                <= 5e-13 * sq[j]
            )
        else:
            with assert_raises(error=StatisticsError.insufficient_samples):
                _ = s.sample_variance()


def test_capacity_empty_reset() raises:
    for size in [-3, 0, (1 << 53) + 1]:
        with assert_raises(error=StatisticsError.invalid_window):
            _ = RollingVariance(size)
    var w = RollingVariance(4)
    _check(w, [])
    with assert_raises(error=StatisticsError.insufficient_samples):
        w.evict()
    for i in range(11):
        w.push(Float64(i))
    w.reset()
    assert_equal(w.capacity(), 4)
    _check(w, [])
    w.push(22)
    _check(w, [22])


def test_window_one_and_spike_expiry() raises:
    var one = RollingVariance(1)
    one.push(1e300)
    one.push(-1e300)
    _check(one, [-1e300])
    var w = RollingVariance(5)
    var data = List[Float64]()
    for i in range(109):
        var x = 1e140 if i % 17 == 3 else 1 + Float64(i % 2) / 8
        w.push(x)
        if len(data) == 5:
            _ = data.pop(0)
        data.append(x)
        _check(w, data)
    w.reset()
    w.push(1e140)
    for _ in range(5):
        w.push(-1)
    assert_equal(w.population_variance(), 0)
    assert_equal(w.mean(), -1)


def test_constant_and_large_offset_cycles() raises:
    for capacity in [2, 3, 16, 31, 127]:
        var w = RollingVariance[4](capacity)
        var data = List[SIMD[.float64, 4]]()
        for i in range(8193):
            var x = SIMD[.float64, 4](
                1e13 + Float64((i * i) % 47) / 32,
                -1e9 + Float64(i % 31) / 4,
                Float64(i % 5) - 2,
                1.25,
            )
            w.push(x)
            if len(data) == capacity:
                _ = data.pop(0)
            data.append(x)
            _check(w, data)
        assert_true(w._front.capacity() <= 4 * capacity + 8)
        assert_true(w._back.capacity() <= 4 * capacity + 8)


def test_interleaved_eviction_against_scalar_columns() raises:
    comptime for width in [1, 2, 4, 8]:
        var w = RollingVariance[width](17)
        var data = List[SIMD[.float64, width]]()
        var scalar = List[RollingVariance[1]]()
        for _ in range(width):
            scalar.append(RollingVariance(17))
        for i in range(1099):
            if len(data) and (i * 43) % 61 < 27:
                w.evict()
                _ = data.pop(0)
                for j in range(width):
                    scalar[j].evict()
            else:
                var row = SIMD[.float64, width](0)
                for j in range(width):
                    row[j] = Float64(((i + j) * 59) % 103 - j)
                    scalar[j].push(row[j])
                if len(data) == 17:
                    _ = data.pop(0)
                w.push(row)
                data.append(row)
            _check(w, data)
            if len(data):
                for j in range(width):
                    assert_equal(w.mean()[j], scalar[j].mean())
                    assert_equal(
                        w.population_variance()[j],
                        scalar[j].population_variance(),
                    )
        while len(data):
            w.evict()
            _ = data.pop(0)
            _check(w, data)


def test_failure_at_transfer_and_during_steady_state() raises:
    comptime V = SIMD[.float64, 2]
    var w = RollingVariance[2](3)
    w.push(V(1, 2))
    w.push(V(2, 3))
    w.push(V(3, 4))
    for k in range(7):
        var before = w.mean()
        var variance = w.sample_variance()
        for x in [nan[.float64](), inf[.float64]()]:
            with assert_raises(error=StatisticsError.nonfinite_input):
                w.push(V(x, 0))
        with assert_raises(error=StatisticsError.arithmetic_overflow):
            w.push(V(42, 1e300))
        assert_equal(len(w), 3)
        assert_equal(w.mean(), before)
        assert_equal(w.sample_variance(), variance)
        w.push(V(Float64(k + 4), Float64(k + 5)))
        assert_equal(w.mean(), V(Float64(k + 3), Float64(k + 4)))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
