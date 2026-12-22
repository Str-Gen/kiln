"""Direct reconstruction of every rolling window."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
