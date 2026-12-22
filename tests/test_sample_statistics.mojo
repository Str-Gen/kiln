"""Sample statistics against sorted copies and independent arithmetic models."""

from std.collections import ImmSpan
from std.math import inf, nan
from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    StatisticsError,
    sample_median,
    median_absolute_deviation,
    sample_median_mad,
)

comptime _Wide = SIMD[DType.int128, 1]


def _sorted_middle(raw: List[Float64]) -> Float64:
    var values = raw.copy()
    sort(values)
    var n = len(values)
    return (values[(n - 1) // 2] + values[n // 2]) / 2


def _check_quarters(input: List[Float64]) raises:
    var saved = input.copy()
    var med = _sorted_middle(input)
    var devs = List[Float64]()
    for x in input:
        devs.append(abs(x - med))
    var mad = _sorted_middle(devs)
    assert_equal(sample_median(input), med)
    assert_equal(median_absolute_deviation(input), mad)
    assert_equal(sample_median_mad(input), (med, mad))
    assert_equal(input, saved)


def test_sample_medians_exhaustive_sorted_model() raises:
    var count = 1
    for n in range(1, 9):
        count *= 3
        for code in range(count):
            var data = List[Float64]()
            var bits = code
            for _ in range(n):
                data.append(Float64(3 * (bits % 3) - 2) * 0.25)
                bits //= 3
            _check_quarters(data)
    for n in [15, 16, 17, 31, 32, 33, 255, 256, 257, 4096, 4097]:
        var rows = List[Float64]()
        for i in range(n):
            rows.append(Float64(min(i, n - i)))
        _check_quarters(rows)
        _check_quarters(List[Float64](length=n, fill=3.5))


def _assert_bits(data: List[Float64], med: Float64, mad: Float64) raises:
    var (m, a) = sample_median_mad(data)
    assert_equal(bitcast[.uint64](m), bitcast[.uint64](med))
    assert_equal(bitcast[.uint64](a), bitcast[.uint64](mad))


def test_sample_medians_rounding_and_extremes() raises:
    var largest = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var tiny = bitcast[.float64](UInt64(1))
    var next = bitcast[.float64](UInt64(0x3FF0000000000001))
    _assert_bits([-largest, largest], 0, largest)
    _assert_bits([largest, largest], largest, 0)
    _assert_bits([-largest, -largest], -largest, 0)
    _assert_bits([-largest, largest, largest], largest, 0)
    _assert_bits([-largest, -largest, largest, largest], 0, largest)
    _assert_bits([largest, 0, -largest, 0], 0, largest / 2)
    _assert_bits([-0.0, 0.0], 0, 0)
    _assert_bits([-0.0], 0, 0)
    _assert_bits([0, tiny], 0, 0)
    _assert_bits([tiny, 2 * tiny], 2 * tiny, 0)
    _assert_bits([0, 3 * tiny], 2 * tiny, 2 * tiny)
    _assert_bits([0, 1, next, 2], 1, 0.5)
    _assert_bits([0, 1, 2, 3, 7, 9], 2.5, 2)
    _assert_bits([-9, -7, -3, -2, -1, 0], -2.5, 2)
    var guarded: List[Float64] = [nan[.float64](), 2, 5, -4, inf[.float64]()]
    assert_equal(
        sample_median_mad(Span(guarded)[1:4]), (Float64(2), Float64(3))
    )


def test_sample_median_exact_integer_oracle() raises:
    # Each input is an exact binary64 integer of at most 52 significant
    # bits. Keep the center doubled and the MAD quadrupled in Int128.
    var state = UInt64(20261222)
    for row in range(8192):
        var n = 2 + row % 31
        var data = List[Float64]()
        var exact = List[_Wide]()
        for _ in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            var value = _Wide(Int(state >> 12) - (1 << 51)) << _Wide(
                Int(state % 61)
            )
            data.append(Float64(value))
            exact.append(value)
        sort(exact)
        var a = (n - 1) // 2
        var b = n // 2
        var twice = exact[a] + exact[b]
        for j in range(n):
            var delta = exact[j] * 2 - twice
            exact[j] = -delta if delta < 0 else delta
        sort(exact)
        var four = exact[a] + exact[b]
        _assert_bits(data, Float64(twice) / 2, Float64(four) / 4)


def test_sample_medians_failures() raises:
    var empty = List[Float64]()
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = sample_median(empty)
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = median_absolute_deviation(empty)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        var data: List[Float64] = [1, 2, bad]
        with assert_raises(error=StatisticsError.nonfinite_input):
            _ = sample_median(data)
        with assert_raises(error=StatisticsError.nonfinite_input):
            _ = sample_median_mad(data)
        assert_equal(data[0], 1)
        assert_equal(data[1], 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
