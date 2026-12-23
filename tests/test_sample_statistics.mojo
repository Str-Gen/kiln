"""Sample statistics against sorted copies and independent arithmetic models."""

from std.collections import ImmSpan
from std.math import inf, nan, sqrt
from std.memory import bitcast
from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    StatisticsError,
    next_permutation,
    spearman_correlation,
    autocorrelation,
    population_shape,
    population_skewness,
    population_excess_kurtosis,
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


def _close(got: Float64, want: Float64, tol: Float64 = 5e-14) raises:
    assert_true(abs(got - want) <= tol * max(Float64(1), abs(want)))


def _check_shape(values: List[Int]) raises:
    var data = List[Float64]()
    var shifted = List[Float64]()
    var n = len(values)
    var s = 0
    var ss = 0
    var cube = 0
    var fourth = 0
    for x in values:
        data.append(Float64(x))
        shifted.append(Float64((1 << 52) - x))
        s += x
        ss += x * x
        cube += x * x * x
        fourth += x * x * x * x
    # n <= 8 and |x| <= 2. All raw moments and expansions fit Int.
    var a = n * ss - s * s
    if a == 0:
        with assert_raises(error=StatisticsError.constant_sample):
            _ = population_shape(data)
        return
    var b = n * n * cube - 3 * n * s * ss + 2 * s * s * s
    var c = (
        n * n * n * fourth
        - 4 * n * n * s * cube
        + 6 * n * s * s * ss
        - 3 * s * s * s * s
    )
    var skew = Float64(b) / (Float64(a) * sqrt(Float64(a)))
    var excess = Float64(c) / Float64(a * a) - 3
    var (g, k) = population_shape(data)
    _close(g, skew)
    _close(k, excess)
    var (r, t) = population_shape(shifted)
    _close(r, -skew)
    _close(t, excess)
    for i in range(n):
        assert_equal(data[i], Float64(values[i]))


def test_population_shape_integer_power_sums() raises:
    for n in range(1, 9):
        for code in range(3**n):
            var word = code
            var values = List[Int]()
            for _ in range(n):
                values.append(2 if word % 3 == 2 else word % 3 - 1)
                word //= 3
            _check_shape(values)


def test_population_shape_extremes_and_rare_values() raises:
    var tiny = bitcast[DType.float64](UInt64(1))
    var largest = bitcast[DType.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    for value in [largest, tiny, 1.0, 1e-250, 1e250]:
        var v: List[Float64] = [-value, 0, value]
        _close(population_skewness(v), 0)
        _close(population_excess_kurtosis(v), -1.5)
        var adjacent: List[Float64] = [0, value]
        var (s, k) = population_shape(adjacent)
        _close(s, 0)
        _close(k, -2)
    for n in [2, 3, 7, 128, 4096, 65537]:
        var sparse = List[Float64](length=n, fill=largest)
        sparse[n // 2] = -largest
        var (s, k) = population_shape(sparse)
        _close(s, Float64(2 - n) / sqrt(Float64(n - 1)))
        _close(k, Float64(n * n) / Float64(n - 1) - 6)


def test_population_shape_undefined() raises:
    var v = List[Float64]()
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = population_shape(v)
    for x in [-0.0, 0.0, 0.0]:
        v.append(x)
        with assert_raises(error=StatisticsError.constant_sample):
            _ = population_skewness(v)
        with assert_raises(error=StatisticsError.constant_sample):
            _ = population_excess_kurtosis(v)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        var data: List[Float64] = [1, 1, bad]
        with assert_raises(error=StatisticsError.nonfinite_input):
            _ = population_shape(data)


def _lag_model(values: List[Int], k: Int) raises:
    var n = len(values)
    var sample = List[Float64]()
    var total = 0
    for v in values:
        sample.append(Float64((1 << 51) + v))
        total += v
    var snapshot = sample.copy()
    var c = autocorrelation(sample, k)
    assert_equal(len(c), k + 1)
    assert_equal(c[0], 1)
    var denom = 0
    # Enumerate ordered index pairs directly, including both endpoints.
    var sums = List[Int](length=k + 1, fill=0)
    for i in range(n):
        var a = n * values[i] - total
        denom += a * a
        for j in range(n):
            var d = j - i
            if 0 <= d and d <= k:
                sums[d] += a * (n * values[j] - total)
    for i in range(k + 1):
        _close(c[i], Float64(sums[i]) / Float64(denom))
        assert_true(abs(c[i]) <= 1)
    assert_equal(snapshot, sample)


def test_lagged_pairs_and_denominator() raises:
    var x: List[Float64] = [1, -1, 1, -1]
    var expected: List[Float64] = [1, -0.75, 0.5, -0.25]
    assert_equal(autocorrelation(x, 3), expected)
    for n in range(2, 34):
        var alternating = List[Int]()
        for j in range(n):
            alternating.append(1 - 2 * (j % 2))
        _lag_model(alternating, 0)
        _lag_model(alternating, n - 1)
        for j in range(n):
            var impulse = List[Int](length=n, fill=0)
            impulse[j] = 1
            _lag_model(impulse, n - 1)
    var state = UInt64(20261222)
    for i in range(1024):
        var n = 2 + i % 63
        var data: List[Int] = [-1, 1]
        for _ in range(2, n):
            state = state * 6364136223846793005 + 1442695040888963407
            data.append(Int(state >> 58) - 32)
        _lag_model(data, i % n)


def test_lagged_domain_and_scaling() raises:
    var empty = List[Float64]()
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = autocorrelation(empty, 0)
    var data: List[Float64] = [0, 0, 0]
    for k in [Int.min, -1, 3, Int.max]:
        with assert_raises(error=StatisticsError.invalid_lag):
            _ = autocorrelation(data, k)
    for k in range(3):
        with assert_raises(error=StatisticsError.constant_sample):
            _ = autocorrelation(data, k)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        data[2] = bad
        with assert_raises(error=StatisticsError.nonfinite_input):
            _ = autocorrelation(data, 0)
    var expected: List[Float64] = [1, 0, -0.5]
    for x in [
        bitcast[DType.float64](UInt64(1)),
        bitcast[DType.float64](UInt64(0x7FEFFFFFFFFFFFFF)),
    ]:
        var v: List[Float64] = [-x, 0, x]
        assert_equal(autocorrelation(v, 2), expected)


def test_lagged_widths_tails_and_guarded_windows() raises:
    var state = UInt64(20261222)
    comptime for width in [1, 2, 4, 8, 16, simd_width_of[Float64]()]:
        var empty = List[Float64]()
        with assert_raises(error=StatisticsError.insufficient_samples):
            _ = autocorrelation[width](empty, 0)
        for n in [
            2,
            3,
            7,
            9,
            15,
            16,
            17,
            31,
            32,
            33,
            63,
            64,
            65,
            127,
            128,
            129,
            255,
            256,
            257,
            511,
            512,
            513,
            4097,
        ]:
            var offset = n % 7 + 1
            var data = List[Float64](
                length=n + offset + 1, fill=inf[.float64]()
            )
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                data[offset + i] = Float64(Int(state >> 32) - 2147483648)
            data[offset] = 1
            data[offset + 1] = -1
            var k = min(n - 1, 33)
            var seen = Span(data)[offset : offset + n]
            var scalar = autocorrelation(seen, k)
            var vector = autocorrelation[width](seen, k)
            assert_equal(len(vector), len(scalar))
            for i in range(k + 1):
                _close(vector[i], scalar[i])
            assert_equal(data[offset - 1], inf[.float64]())
            assert_equal(data[offset + n], inf[.float64]())


def test_spearman_untied_permutations() raises:
    for n in range(2, 9):
        var x = List[Float64]()
        var y = List[Float64]()
        for i in range(n):
            x.append(Float64(i * i))
            y.append(Float64(i))
        var seen = 0
        while True:
            var squares = 0
            for i in range(n):
                var diff = Int(y[i]) - i
                squares += diff * diff
            var expected = 1 - Float64(6 * squares) / Float64(n * (n * n - 1))
            _close(spearman_correlation(x, y), expected)
            seen += 1
            if not next_permutation(y):
                break
        if n == 8:
            assert_equal(seen, 40320)


def _small_ranks(data: List[Float64]) -> List[Float64]:
    # Average one-based positions by counting smaller and equal values.
    var result = List[Float64]()
    for x in data:
        var less = 0
        var equal = 0
        for y in data:
            less += Int(y < x)
            equal += Int(y == x)
        result.append(Float64(less) + Float64(equal + 1) / 2)
    return result^


def _check_spearman(x: List[Float64], y: List[Float64]) raises:
    var a = _small_ranks(x)
    var b = _small_ranks(y)
    var total = Float64(0)
    var sx = Float64(0)
    var sy = Float64(0)
    var mean = Float64(len(x) + 1) / 2
    for i in range(len(x)):
        var u = a[i] - mean
        var v = b[i] - mean
        total += u * v
        sx += u * u
        sy += v * v
    if sx == 0 or sy == 0:
        with assert_raises(error=StatisticsError.constant_sample):
            _ = spearman_correlation(x, y)
    else:
        var expected = total / sqrt(sx * sy)
        var a_before = x.copy()
        var b_before = y.copy()
        _close(spearman_correlation(x, y), expected)
        _close(spearman_correlation(y, x), expected)
        assert_equal(a_before, x)
        assert_equal(b_before, y)


def test_spearman_ties_signed_zero_and_magnitudes() raises:
    # All pairs of four-element ternary words.
    for code in range(6561):
        var x = List[Float64]()
        var y = List[Float64]()
        var digits = code
        for _ in range(4):
            x.append(Float64(digits % 3))
            digits //= 3
            y.append(Float64(digits % 3))
            digits //= 3
        _check_spearman(x, y)
    var state = UInt64(20261222)
    for n in range(1, 151):
        var a = List[Float64]()
        var b = List[Float64]()
        for _ in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            a.append(Float64(state >> 61))
            b.append(Float64((state >> 40) % 19))
        _check_spearman(a, b)
    var big = bitcast[DType.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    var tiny = bitcast[DType.float64](UInt64(1))
    var x: List[Float64] = [-big, -tiny, 0, -0.0, tiny, big]
    var y: List[Float64] = [5, 3, 2, 1, 1, -1]
    _check_spearman(x, y)
    _close(spearman_correlation(x, x), 1)
    _close(spearman_correlation(Span(x)[1:4], Span(y)[2:5]), -1)


def test_spearman_bad_inputs() raises:
    var empty = List[Float64]()
    var a: List[Float64] = [1, 2]
    with assert_raises(error=StatisticsError.insufficient_samples):
        _ = spearman_correlation(empty, empty)
    with assert_raises(error=StatisticsError.length_mismatch):
        _ = spearman_correlation(a, empty)
    for bad in [nan[.float64](), inf[.float64](), -inf[.float64]()]:
        var b: List[Float64] = [1, bad]
        var constant: List[Float64] = [1, 1]
        with assert_raises(error=StatisticsError.nonfinite_input):
            _ = spearman_correlation(b, a)
        with assert_raises(error=StatisticsError.nonfinite_input):
            _ = spearman_correlation(constant, b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
