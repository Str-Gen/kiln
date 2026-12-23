"""Streaming moments against exact sums and an independent two-pass List model."""

from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import inf, nan
from datastructures import RunningStats, StatisticsError


def _check(stats: RunningStats, data: List[Float64]) raises:
    var n = len(data)
    assert_equal(stats.count(), n)
    if n == 0:
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = stats.mean()
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = stats.population_variance()
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = stats.sample_variance()
        return
    # Compute an independent sum and then square deviations in a second pass.
    # Work in translated coordinates so rounding the final mean at a large
    # offset does not also perturb the variance reference.
    var a = data[0]
    var total = Float64(0)
    var radius = Float64(0)
    for x in data:
        total += x - a
        radius = max(radius, abs(x - a))
    var u = total / Float64(n)
    var m2 = Float64(0)
    var error = Float64(0)
    for x in data:
        var d = (x - a) - u
        var term = d * d - error
        var next = m2 + term
        error = (next - m2) - term
        m2 = next
    comptime eps = Float64(1) / Float64(1 << 52)
    var scale = 32 * Float64(n) * eps
    var mean_error = 2 * eps * abs(a + u) + scale * radius
    var variance_error = scale * m2 / Float64(n) + (scale * radius) ** 2
    assert_true(abs(stats.mean() - (a + u)) <= mean_error)
    assert_true(
        abs(stats.population_variance() - m2 / Float64(n)) <= variance_error
    )
    if n < 2:
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = stats.sample_variance()
    else:
        assert_true(
            abs(stats.sample_variance() - m2 / Float64(n - 1))
            <= 2 * variance_error
        )


def test_empty_singleton_identity_and_reset() raises:
    var stats = RunningStats()
    _check(stats, [])
    stats.update(7.5)
    _check(stats, [7.5])
    var other = RunningStats()
    stats.merge(other)
    other.merge(stats)
    stats.reset()
    _check(stats, [])
    _check(other, [7.5])
    other.update(-2.5)
    assert_equal(other.mean(), 2.5)
    assert_equal(other.population_variance(), 25.0)
    assert_equal(other.sample_variance(), 50.0)
    stats.merge(other)
    stats.update(2.5)
    _check(other, [7.5, -2.5])
    _check(stats, [7.5, -2.5, 2.5])


def test_exact_reductions() raises:
    var block = SIMD[.float64, 8](-7, -5, -3, -1, 1, 3, 5, 7)
    var mean = block.reduce_add() / 8
    var diff = block - mean
    var m2 = (diff * diff).reduce_add()
    var stats = RunningStats()
    comptime for i in range(8):
        stats.update(block[i])
    assert_equal(stats.count(), 8)
    assert_equal(stats.mean(), mean)
    assert_equal(stats.population_variance(), m2 / 8)
    assert_equal(stats.sample_variance(), m2 / 7)
    var data: List[Float64] = [2, 4, 4, 4, 5, 5, 7, 9]
    stats.reset()
    stats.update_all(data)
    assert_equal(stats.mean(), 5.0)
    assert_equal(stats.population_variance(), 4.0)


def _exercise(data: List[Float64]) raises:
    var stats = RunningStats()
    var other = RunningStats()
    for x in data:
        stats.update(x)
    _check(stats, data)
    other.update_all(data)
    _check(other, data)
    if len(data) > 0:
        assert_equal(stats.mean(), other.mean())
        assert_equal(stats.population_variance(), other.population_variance())
    var n = len(data)
    var data_mean = stats.mean() if n else Float64(0)
    var data_variance = stats.population_variance() if n else Float64(0)
    for k in [0, min(1, n), n // 2, max(n - 1, 0), n]:
        stats.reset()
        other.reset()
        stats.update_all(Span(data)[:k])
        other.update_all(Span(data)[k:])
        var continued = stats.copy()
        continued.update_all(Span(data)[k:])
        if n:
            assert_equal(continued.mean(), data_mean)
            assert_equal(continued.population_variance(), data_variance)
        var reverse = other.copy()
        reverse.merge(stats)
        stats.merge(other)
        _check(stats, data)
        _check(reverse, data)
        assert_equal(other.count(), n - k)
    stats.reset()
    var begin = 0
    while begin < n:
        var end = min(n, begin + 1 + begin % 23)
        other.reset()
        other.update_all(Span(data)[begin:end])
        stats.merge(other)
        begin = end
    _check(stats, data)


def test_permutations_partitions_and_scale() raises:
    _exercise([])
    _exercise([1.0])
    _exercise([3.0, -3.0, 7.0, -7.0])
    _exercise(List[Float64](length=4097, fill=1e120))
    for n in [2, 3, 7, 8, 15, 16, 17, 127, 1025, 65539]:
        var data = List[Float64](capacity=n)
        for mode in range(4):
            data.clear()
            var state = UInt64(20261221)
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var z = Float64(Int(state >> 56) - 128)
                if mode == 0:
                    data.append(z)
                elif mode == 1:
                    data.append(1e12 + z / 4096)
                elif mode == 2:
                    data.append(z / Float64(1 << 40))
                else:
                    data.append(7.0 if i else -19.0)
            _exercise(data)
            data.reverse()
            _exercise(data)
            sort(data)
            _exercise(data)


def test_repeated_doubling_and_count_limit() raises:
    var stats = RunningStats()
    stats.update(-1)
    stats.update(1)
    for i in range(52):
        var copy = stats.copy()
        stats.merge(copy)
        assert_equal(stats.count(), 1 << (i + 2))
        assert_equal(stats.mean(), 0.0)
        assert_equal(stats.population_variance(), 1.0)
    var other = RunningStats()
    stats.merge(other)
    var empty = List[Float64]()
    stats.update_all(empty)
    other.update(7)
    with assert_raises(error=StatisticsError.count_overflow):
        stats.update(7)
    with assert_raises(error=StatisticsError.count_overflow):
        stats.merge(other)
    var values: List[Float64] = [4, 5]
    with assert_raises(error=StatisticsError.count_overflow):
        stats.update_all(values)
    assert_equal(stats.count(), 1 << 53)
    assert_equal(stats.mean(), 0.0)
    assert_equal(stats.population_variance(), 1.0)


def test_atomic_failures() raises:
    var stats = RunningStats()
    stats.update(0)
    for x in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        with assert_raises(error=StatisticsError.nonfinite_input):
            stats.update(x)
        var values: List[Float64] = [1, 2, 3, x]
        with assert_raises(error=StatisticsError.nonfinite_input):
            stats.update_all(values)
        _check(stats, [0.0])
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        stats.update(1e200)
    var other = RunningStats()
    other.update(1e200)
    with assert_raises(error=StatisticsError.arithmetic_overflow):
        stats.merge(other)
    _check(stats, [0.0])
    _check(other, [1e200])
    # A finite correction even though the unscaled square would overflow.
    stats.update(1.5e154)
    assert_true(stats.population_variance() > 5.6e307)
    assert_true(stats.population_variance() < 5.7e307)
    var bad = RunningStats()
    bad._m2 = -1
    with assert_raises(error=StatisticsError.invalid_state):
        stats.merge(bad)
    with assert_raises(error=StatisticsError.invalid_state):
        _ = bad.mean()
    with assert_raises(error=StatisticsError.invalid_state):
        bad.update(0)
    bad.reset()
    _check(bad, [])


def test_invalid_partition_and_nearly_full_count() raises:
    var left = RunningStats()
    left.update(42)
    for i in range(5):
        var bad = RunningStats()
        match i:
            case 0:
                bad._count = -1
            case 1:
                bad._count = (1 << 53) + 1
            case 2:
                bad._anchor = 1
            case 3:
                bad.update(5)
                bad._offset = 1
            case _:
                bad._m2 = inf[.float64]()
        with assert_raises(error=StatisticsError.invalid_state):
            left.merge(bad)
        with assert_raises(error=StatisticsError.invalid_state):
            bad.merge(left)
        _check(left, [42.0])
    # Build exactly 2^53 - 1 samples without reaching inside the state.
    var almost = RunningStats()
    for _ in range(53):
        almost.merge(left)
        var part = left.copy()
        left.merge(part)
    assert_equal(almost.count(), (1 << 53) - 1)
    var pair: List[Float64] = [41, 43]
    with assert_raises(error=StatisticsError.count_overflow):
        almost.update_all[2](pair)
    almost.update(41)
    assert_equal(almost.count(), 1 << 53)
    assert_equal(almost.mean(), 42.0)
    assert_true(almost.population_variance() > 0)


def _batch[width: Int](data: List[Float64]) raises:
    var guarded: List[Float64] = [nan[.float64]()]
    guarded.extend(Span(data))
    guarded.append(inf[.float64]())
    var stats = RunningStats()
    var begin = min(3, len(data))
    stats.update_all(Span(data)[:begin])
    var rest = Span(guarded)[1 + begin : len(data) + 1]
    stats.update_all[width](rest)
    _check(stats, data)
    var repeat = RunningStats()
    repeat.update_all(Span(data)[:begin])
    repeat.update_all[width](rest)
    if len(data):
        assert_equal(repeat.mean(), stats.mean())
        assert_equal(repeat.population_variance(), stats.population_variance())
    var all = RunningStats()
    all.update_all[width](Span(guarded)[1 : len(data) + 1])
    _check(all, data)


def test_lanes_alignment_and_tails() raises:
    comptime native = simd_width_of[Float64]()
    var data = List[Float64]()
    for i in range(2 * native + 33):
        _batch[1](data)
        _batch[2](data)
        _batch[4](data)
        _batch[native](data)
        data.append(1e12 + Float64((i % 7) - 3) / 4096)
    for i in range(65539):
        data.append(1e12 - Float64(i % 37) / 4096)
    _batch[2](data)
    _batch[native](data)


def test_rejected_lanes_and_tail_leave_receiver_unchanged() raises:
    comptime width = simd_width_of[Float64]()
    var stats = RunningStats()
    stats.update(41.5)
    var data = List[Float64](length=8 * width + 1, fill=1)
    for i in range(len(data)):
        data[i] = nan[.float64]()
        with assert_raises(error=StatisticsError.nonfinite_input):
            stats.update_all[width](data)
        _check(stats, [41.5])
        data[i] = 1e200
        with assert_raises(error=StatisticsError.arithmetic_overflow):
            stats.update_all[width](data)
        _check(stats, [41.5])
        data[i] = 1


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
