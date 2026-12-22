"""Check sample summaries independently before timing immutable batches."""

from std.benchmark import black_box, keep
from std.math import sqrt
from std.sys import simd_width_of
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import (
    autocorrelation,
    lower_bound,
    upper_bound,
    spearman_correlation,
    sample_median,
    median_absolute_deviation,
    population_shape,
)
from timing import header, report


def _observations(n: Int, mode: Int, variant: Int) -> List[Float64]:
    var state = UInt64(20261222 + 17 * variant)
    var data = List[Float64](capacity=n)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var value = Int(state >> 32) % 200001 - 100000
        if mode == 1:
            value = Int(state >> 32) % 7 - 3
        elif mode == 2:
            value = min(i, n - i) + variant
        elif mode == 3:
            value = 7 + variant
        data.append(Float64(value))
    return data^


def _middle(data: List[Float64]) -> Float64:
    var buffer = data.copy()
    sort(buffer)
    var n = len(buffer)
    return (buffer[(n - 1) // 2] + buffer[n // 2]) / 2


def _location[mad: Bool](n: Int, mode: Int, label: StringSpan) raises:
    var samples = List[List[Float64]]()
    for r in range(4):
        var data = _observations(n, mode, r)
        var center = _middle(data)
        assert_equal(sample_median(data), center)
        var dev = List[Float64](capacity=n)
        for x in data:
            dev.append(abs(x - center))
        assert_equal(median_absolute_deviation(data), _middle(dev))
        samples.append(data^)
    var iterations = max(4, min(2048, 32768 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            var data = black_box(Span(samples[i % 4]))
            var value: Float64
            comptime if mad:
                value = median_absolute_deviation(data)
            else:
                value = sample_median(data)
            keep(value)
            checksum += Int(value * 4)
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def _shape(n: Int, mode: Int, label: StringSpan) raises:
    var samples = List[List[Float64]]()
    for r in range(4):
        var data = _observations(n, mode, r)
        # Inputs are modest integers. A direct, unscaled two-pass model
        # suffices for preflight in this driver.
        var total = Float64(0)
        for x in data:
            total += x
        var mean = total / Float64(n)
        var a = Float64(0)
        var b = Float64(0)
        var c = Float64(0)
        for x in data:
            var delta = x - mean
            a += delta * delta
            b += delta * delta * delta
            c += delta * delta * delta * delta
        var (g, k) = population_shape(data)
        assert_true(abs(g - b / (a * sqrt(a / Float64(n)))) < 1e-10)
        assert_true(abs(k - (c * Float64(n) / (a * a) - 3)) < 1e-10)
        samples.append(data^)
    var iterations = max(4, min(2048, 32768 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            var data = black_box(Span(samples[i % 4]))
            var (g, k) = population_shape(data)
            keep(g)
            keep(k)
            checksum += Int((g + 5) * 65536 + 0.5) + Int((k + 4) * 65536 + 0.5)
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def _signal(n: Int, mode: Int) -> List[Float64]:
    if mode == 1:
        var data = List[Float64]()
        for i in range(n):
            data.append(Float64(1 - 2 * (i % 2)))
        return data^
    if mode == 2:
        var impulse = List[Float64](length=n, fill=0)
        impulse[n // 2] = 1
        return impulse^
    return _observations(n, 0, 0)


def _lags[
    width: Int
](n: Int, k: Int, mode: Int, label: StringSpan, variant: StringSpan) raises:
    var data = _signal(n, mode)
    var result = autocorrelation[width](data, k)
    assert_equal(len(result), k + 1)
    var total = Float64(0)
    for x in data:
        total += x
    var mean = total / Float64(n)
    var denominator = Float64(0)
    for x in data:
        denominator += (x - mean) * (x - mean)
    for h in range(k + 1):
        var product = Float64(0)
        for i in range(h, n):
            product += (data[i] - mean) * (data[i - h] - mean)
        assert_true(abs(product / denominator - result[h]) < 1e-10)
    var iterations = max(1, min(2048, 131072 // (n * (k + 1))))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            var sample_data = black_box(Span(data))
            var out_lags = autocorrelation[width](sample_data, k)
            keep(Span(out_lags))
            checksum += Int((out_lags[k] + out_lags[1] + 3) * 8192 + 0.375193)
        var elapsed = perf_counter_ns() - start
        report(label, n, variant, sample, iterations, elapsed, checksum)


def _lag_batch(n: Int, k: Int, mode: Int, label: StringSpan) raises:
    _lags[1](n, k, mode, label, "scalar")
    _lags[simd_width_of[Float64]()](n, k, mode, label, "native")


def _rank_pair(n: Int, mode: Int) -> Tuple[List[Float64], List[Float64]]:
    if mode == 2:
        var a = List[Float64]()
        var b = List[Float64]()
        for i in range(n):
            a.append(Float64(i))
            b.append(Float64(n - i))
        return a^, b^
    return _observations(n, mode, 0), _observations(n, mode, 1)


def _position_ranks(v: List[Float64]) -> List[Float64]:
    var ordered = v.copy()
    sort[stable=True](ordered)
    var result = List[Float64](capacity=len(v))
    for x in v:
        var lo = lower_bound(ordered, x)
        var hi = upper_bound(ordered, x)
        result.append(Float64(lo + hi - len(v)) / 2)
    return result^


def _spearman(n: Int, mode: Int, label: StringSpan) raises:
    var (x, y) = _rank_pair(n, mode)
    var a = _position_ranks(x)
    var b = _position_ranks(y)
    var aa = Float64(0)
    var bb = Float64(0)
    var ab = Float64(0)
    for i in range(n):
        aa += a[i] * a[i]
        bb += b[i] * b[i]
        ab += a[i] * b[i]
    assert_true(abs(spearman_correlation(x, y) - ab / sqrt(aa * bb)) < 1e-12)
    var iterations = max(1, min(512, 16384 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            var v1 = black_box(Span(x))
            var v2 = black_box(Span(y))
            var rho = spearman_correlation(v1, v2)
            keep(rho)
            checksum += Int((rho + 2) * 65536 + 0.5)
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def main() raises:
    header()
    for n in [1, 8, 31, 256, 4097, 65536]:
        _location[False](n, 0, "median-uniform")
        _location[True](n, 0, "mad-uniform")
        _location[False](n, 1, "median-ties")
        _location[True](n, 1, "mad-ties")
        _location[False](n, 2, "median-mountain")
        _location[True](n, 2, "mad-mountain")
        _location[False](n, 3, "median-equal")
        _location[True](n, 3, "mad-equal")
        if n > 1:
            _shape(n, 0, "shape-uniform")
            _shape(n, 1, "shape-ties")
            _shape(n, 2, "shape-mountain")
            _lag_batch(n, 1, 0, "lag-one")
            _lag_batch(n, min(n - 1, 32), 1, "lag-alternating")
            _lag_batch(n, min(n - 1, 32), 2, "lag-impulse")
            _lag_batch(n, min(n - 1, 256), 0, "lag-long")
            _spearman(n, 0, "spearman-uniform")
            _spearman(n, 1, "spearman-ties")
            _spearman(n, 2, "spearman-reverse")
