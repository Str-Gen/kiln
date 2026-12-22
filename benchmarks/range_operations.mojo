"""Guarded span operations. Input preparation and validation are untimed."""

from std.benchmark import black_box, keep
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import next_permutation, prev_permutation
from datastructures.range_operations import _rotate
from timing import header, report


def _rotation[native: Bool](n: Int, pivot: Int, label: StringSpan) raises:
    var iterations = max(2, min(8192, 262144 // n))
    var stride = n + 2
    var source = List[Int](capacity=iterations * stride)
    for row in range(iterations):
        source.append(-1)
        for i in range(n):
            source.append((17 * i + 7 * row) % 65521)
        source.append(-2)
    var batch = source.copy()
    for row in range(iterations):
        var first = row * stride + 1
        _rotate[native](Span(batch)[first : first + n], pivot)
        for i in range(n):
            assert_equal(batch[first + i], source[first + (i + pivot) % n])
        assert_equal(batch[first - 1], -1)
        assert_equal(batch[first + n], -2)
    for sample in range(-2, 7):
        batch.clear()
        batch.extend(Span(source))
        var checksum = 0
        var start = perf_counter_ns()
        for row in range(iterations):
            var first = row * stride + 1
            var window = Span(batch)[first : first + n]
            _rotate[native](black_box(window), black_box(pivot))
            keep(window)
            checksum += window[0]
        var elapsed = perf_counter_ns() - start
        report(
            label,
            n,
            "auto" if native else "scalar",
            sample,
            iterations,
            elapsed,
            checksum,
        )


def _permutation(n: Int, pattern: Int, label: StringSpan) raises:
    # Each iteration advances then returns to the original arrangement.
    var original = List[Int](capacity=n)
    var expected = List[Int](capacity=n)
    for i in range(n):
        if pattern == 0:
            original.append(i)
            expected.append(i if i < n - 2 else 2 * n - 3 - i)
        elif pattern == 1:
            original.append(n - 1 - i)
            expected.append(i)
        else:
            original.append(n - 2 if not i else n - 1 if i == 1 else n - 1 - i)
            expected.append(n - 1 if not i else i - 1)
    var data = original.copy()
    assert_equal(next_permutation(data), pattern != 1)
    assert_equal(data, expected)
    assert_equal(prev_permutation(data), pattern != 1)
    assert_equal(data, original)
    var iterations = 65536 if not pattern else max(4, min(65536, 262144 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            checksum += Int(next_permutation(black_box(Span(data))))
            keep(Span(data))
            checksum += data[n - 1]
            checksum += Int(prev_permutation(black_box(Span(data))))
            keep(Span(data))
            checksum += data[0]
        var elapsed = perf_counter_ns() - start
        assert_equal(data, original)
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def main() raises:
    header()
    for n in [3, 17, 63, 64, 65, 127, 128, 129, 257, 4099, 65539, 1048579]:
        _rotation[False](n, 1, "left")
        _rotation[True](n, 1, "left")
        _rotation[False](n, n // 2, "half")
        _rotation[True](n, n // 2, "half")
        _rotation[False](n, n - 1, "right")
        _rotation[True](n, n - 1, "right")
    for n in [3, 17, 257, 4099, 65539]:
        _permutation(n, 0, "step")
        _permutation(n, 1, "wrap")
        _permutation(n, 2, "suffix")
