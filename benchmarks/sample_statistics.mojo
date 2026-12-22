"""Check sample summaries independently before timing immutable batches."""

from std.benchmark import black_box, keep
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import sample_median, median_absolute_deviation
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
