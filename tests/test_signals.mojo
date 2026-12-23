"""Direct signal models independent of chunk size and internal storage."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.math import inf, nan
from datastructures import FIRFilter, SignalError


def _samples(n: Int, v: Int) -> List[Float64]:
    var x = List[Float64]()
    for i in range(n):
        x.append(Float64((17 * i + 5 * v) % 19 - 9) / 8)
    return x^


def _convolve(x: List[Float64], h: List[Float64]) -> List[Float64]:
    # Scatter each input to all future positions up to the requested length.
    var y = List[Float64](length=len(x), fill=0)
    for i in range(len(x)):
        for j in range(len(h)):
            if i + j < len(y):
                y[i + j] += x[i] * h[j]
    return y^


def _part(data: List[Float64], start: Int, count: Int) -> List[Float64]:
    var out_values = List[Float64]()
    for i in range(count):
        out_values.append(data[start + i])
    return out_values^


def test_fir_every_split() raises:
    for m in range(10):
        var taps = _samples(m, 1)
        var depth = max(m - 1, 0)
        var initial = _samples(depth, 2)
        for n in range(21):
            var x = _samples(n, 3)
            var padded = initial.copy()
            padded.extend(Span(x))
            var y = _convolve(padded, taps)
            var expected = _part(y, depth, n)
            for split in range(n + 1):
                var f = FIRFilter(taps, initial)
                assert_equal(len(f), m)
                var actual = f.feed(x[:split])
                assert_equal(actual, _part(expected, 0, split))
                assert_equal(f.history(), _part(padded, split, depth))
                assert_equal(len(f.feed(x[:0])), 0)
                var other = f.copy()
                actual.extend(f.feed(x[split:]))
                assert_equal(actual, expected)
                assert_equal(f.history(), _part(padded, n, depth))
                for i in range(split, n):
                    var single = other.feed(x[i : i + 1])
                    assert_equal(single[0], expected[i])
                assert_equal(f.history(), other.history())
                f.reset(initial)
                assert_equal(f.feed(x), expected)
            assert_equal(x, _samples(n, 3))
        assert_equal(taps, _samples(m, 1))
        assert_equal(initial, _samples(depth, 2))


def test_fir_impulse_and_copied_inputs() raises:
    var x: List[Float64] = [1, 0, 0, 0, 0]
    var h: List[Float64] = [1, -2, 3, 7, -4]
    var initial = List[Float64](length=4, fill=0)
    var f = FIRFilter(h, initial)
    var expected = h.copy()
    h.clear()
    initial.clear()
    assert_equal(f.feed(x), expected)
    var h1: List[Float64] = [-1]
    var one = FIRFilter(h1, initial)
    assert_equal(one.feed(x)[0], Float64(-1))
    var empty = FIRFilter(h, initial)
    assert_equal(empty.feed(x), List[Float64](length=5, fill=0))
    assert_equal(len(empty.history()), 0)


def test_fir_rejections_are_atomic() raises:
    var h: List[Float64] = [2, 1, -1]
    var history: List[Float64] = [3, 4]
    var data: List[Float64] = [1, 2, 1e308]
    with assert_raises(error=SignalError.invalid_history()):
        _ = FIRFilter(h, history[:1])
    with assert_raises(error=SignalError.invalid_history()):
        _ = FIRFilter(h[:0], history)
    var f = FIRFilter(h, history)
    with assert_raises(error=SignalError.arithmetic_failure()):
        _ = f.feed(data)
    assert_equal(f.history(), history)
    for bad in [inf[.float64](), nan[.float64]()]:
        data[2] = bad
        with assert_raises(error=SignalError.nonfinite_input()):
            _ = f.feed(data)
        with assert_raises(error=SignalError.nonfinite_input()):
            _ = f.reset(data[1:])
        with assert_raises(error=SignalError.nonfinite_input()):
            _ = FIRFilter(data, history)
        with assert_raises(error=SignalError.nonfinite_input()):
            _ = FIRFilter(h, data[1:])
        assert_equal(f.history(), history)
    with assert_raises(error=SignalError.invalid_history()):
        _ = f.reset(data[:1])
    assert_equal(f.history(), history)
    var valid = f.feed(data[:2])
    assert_equal(valid[0], Float64(3))
    assert_equal(valid[1], Float64(1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
