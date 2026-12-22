"""Direct reconstruction of every rolling window."""

from std.collections import Set
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    TimeWindowSum,
    SlidingDistinct,
    SlidingMedian,
    SlidingExtrema,
    WindowError,
)


def _series(n: Int, mode: Int, v: Int) -> List[Int]:
    var a = List[Int](capacity=n)
    var state = UInt64(20261222 + 17 * v)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        if mode == 0:
            a.append(Int(state >> 48) - 32768)
        elif mode == 1:
            a.append(Int(state >> 61) - 4)
        elif mode == 2:
            a.append(i + v)
        else:
            a.append((1 if (i + v) % 2 else -1) * (i % 31))
    return a^


def test_extrema_windows() raises:
    for mode in range(4):
        var data = _series(1025, mode, 0)
        for width in [1, 2, 3, 7, 32, 63, 256, 1026]:
            var window = SlidingExtrema[Int](width)
            assert_equal(len(window), 0)
            for i in range(len(data)):
                var first = max(0, i + 1 - width)
                var low = first
                var high = first
                for j in range(first + 1, i + 1):
                    if data[j] < data[low]:
                        low = j
                    if data[j] > data[high]:
                        high = j
                var pair = window.push(data[i])
                assert_equal(len(window), i + 1 - first)
                assert_equal(pair.low.index, low)
                assert_equal(pair.high.index, high)
                assert_equal(pair.low.value, data[low])
                assert_equal(pair.high.value, data[high])
            window.reset()
            assert_equal(len(window), 0)
            assert_equal(window.push(-1).high.index, 0)


def test_extrema_ties() raises:
    with assert_raises(error=WindowError.invalid_width()):
        _ = SlidingExtrema[Int](0)
    with assert_raises(error=WindowError.invalid_width()):
        _ = SlidingExtrema[String](-1)
    var window = SlidingExtrema[String](3)
    var name = String("b")
    var held = window.push(name)
    name = String("c")
    _ = window.push("b")
    _ = window.push(name)
    var third = window.push("b")
    assert_equal(third.low.index, 1)
    assert_equal(third.high.value, "c")
    assert_equal(held.low.value, "b")
    var constant = SlidingExtrema[Int](31)
    for i in range(4097):
        var got = constant.push(3)
        assert_equal(got.low.index, max(0, i - 30))
        assert_equal(got.high.index, got.low.index)


def test_exact_sliding_median() raises:
    for mode in range(4):
        var data = _series(1025, mode, 1)
        for width in [1, 2, 3, 7, 32, 63, 256, 1026]:
            var window = SlidingMedian[Int](width)
            for i in range(len(data)):
                var observed = window.push(data[i])
                var sorted = List[Int]()
                sorted.extend(data[max(0, i + 1 - width) : i + 1])
                sort(sorted)
                assert_equal(len(window), len(sorted))
                assert_equal(observed.lower, sorted[(len(sorted) - 1) // 2])
                assert_equal(observed.upper, sorted[len(sorted) // 2])
            window.reset()
            assert_equal(len(window), 0)
            assert_equal(window.push(7).upper, 7)


def test_sliding_median_expiration() raises:
    with assert_raises(error=WindowError.invalid_width()):
        _ = SlidingMedian[Int](0)
    with assert_raises(error=WindowError.invalid_width()):
        _ = SlidingMedian[Int](Int.max)
    var extremes = SlidingMedian[Int](2)
    _ = extremes.push(Int.min)
    var pair = extremes.push(Int.max)
    assert_equal(pair.lower, Int.min)
    assert_equal(pair.upper, Int.max)
    var repeated = extremes.push(Int.max)
    assert_equal(repeated.lower, Int.max)
    assert_equal(repeated.upper, Int.max)
    var words = SlidingMedian[String](3)
    _ = words.push("a")
    _ = words.push("c")
    _ = words.push("c")
    var held = words.push("b")
    _ = words.push("a")
    words.reset()
    assert_equal(held.lower, "c")
    assert_equal(held.upper, "c")


def test_sliding_distinct_rebuild() raises:
    for mode in range(4):
        var data = _series(1025, mode, 1)
        for width in [1, 2, 3, 7, 32, 63, 256, 1026]:
            var window = SlidingDistinct[Int](width)
            var slots = window.capacity()
            assert_true(slots <= max(8, 4 * width))
            for i in range(len(data)):
                var all_keys = Set[Int]()
                var counts = Dict[Int, Int]()
                var first = max(0, i + 1 - width)
                for j in range(first, i + 1):
                    var key = data[j]
                    all_keys.add(key)
                    counts[key] = counts.get(key, 0) + 1
                assert_equal(window.push(data[i]), len(all_keys))
                assert_equal(len(window), i + 1 - first)
                assert_equal(window.capacity(), slots)
                assert_equal(window.frequency(data[i]), counts[data[i]])
                if first:
                    var evicted = data[first - 1]
                    assert_equal(
                        window.frequency(evicted), counts.get(evicted, 0)
                    )
            window.reset()
            assert_equal(len(window), 0)
            assert_equal(window.distinct(), 0)


def test_sliding_distinct_churn() raises:
    with assert_raises(error=WindowError.invalid_width()):
        _ = SlidingDistinct[Int](0)
    with assert_raises(error=WindowError.invalid_width()):
        _ = SlidingDistinct[Int](Int.max)
    var words = SlidingDistinct[String](2)
    assert_equal(words.push("é"), 1)
    assert_equal(words.push("é"), 1)
    assert_equal(words.push(""), 2)
    assert_equal(words.push(""), 1)
    assert_equal(words.frequency("é"), 0)
    var churn = SlidingDistinct[Int](17)
    var cap = churn.capacity()
    for i in range(65539):
        assert_equal(churn.push(i), min(i + 1, 17))
        assert_equal(churn.capacity(), cap)
        assert_equal(churn.frequency(i - 17), 0)


comptime _Wide = SIMD[DType.int128, 1]


def test_time_window_model() raises:
    for duration in [0, 1, 7, 64, 100000, Int.max]:
        var window = TimeWindowSum(duration)
        var times = List[Int]()
        var values = _series(1025, 0, 1)
        var now = -500
        for i in range(len(values)):
            now += (i % 7) // 2
            if i % 100 == 99:
                now += 20000
            times.append(now)
            var total = _Wide(0)
            var count = 0
            for j in range(i + 1):
                if _Wide(times[j]) >= _Wide(now) - _Wide(duration):
                    total += _Wide(values[j])
                    count += 1
            assert_true(window.push(now, values[i]) == total)
            assert_equal(len(window), count)
            if i % 37 == 0:
                with assert_raises(error=WindowError.late_event()):
                    _ = window.push(now - 1, 999)
                assert_equal(len(window), count)
                assert_true(window.total() == total)
        window.reset()
        assert_equal(len(window), 0)
        assert_true(window.total() == 0)
        assert_true(window.push(Int.min, 5) == 5)


def test_time_window_boundaries() raises:
    with assert_raises(error=WindowError.invalid_duration()):
        _ = TimeWindowSum(-1)
    var w = TimeWindowSum(Int.max)
    assert_true(w.push(Int.min, Int.max) == _Wide(Int.max))
    assert_true(w.push(-1, Int.max) == _Wide(Int.max) * 2)
    assert_true(w.advance(0) == _Wide(Int.max))
    assert_true(w.push(0, Int.min) == -1)
    assert_true(w.advance(Int.max) == _Wide(Int.min))
    var equal = TimeWindowSum(0)
    assert_true(equal.advance(-1) == 0)
    assert_true(equal.push(0, 3) == 3)
    assert_true(equal.push(0, 4) == 7)
    assert_true(equal.advance(1) == 0)
    with assert_raises(error=WindowError.late_event()):
        _ = equal.advance(0)
    assert_equal(len(equal), 0)
    with assert_raises(error=WindowError.late_event()):
        _ = equal.push(0, 9)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
