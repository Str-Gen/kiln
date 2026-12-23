"""Guarded span operations. Input preparation and validation are untimed."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.testing import assert_equal
from std.time import perf_counter_ns
from std.sys import simd_width_of
from datastructures import (
    first_mismatch,
    last_mismatch,
    minmax_indices,
    next_permutation,
    prev_permutation,
)
from datastructures.range_operations import _rotate
from timing import header, measure, report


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


def _mismatch[width: Int](n: Int, pattern: Int, label: StringSpan) raises:
    var left = List[UInt8](length=n + 1, fill=0)
    var right = List[UInt8](length=n + 3, fill=0)
    for i in range(n):
        var value = UInt8((i * 17 + 97) % 256)
        left[i + 1] = value
        right[i + 3] = value
    var x = Span(left)[1:]
    var y = Span(right)[3:]
    var first = -1
    var last = -1
    if pattern == 1:
        y[0] ^= 1
        y[n - 1] ^= 1
        first = 0
        last = n - 1
    elif pattern == 2:
        y[n // 2] ^= 1
        first = n // 2
        last = first

    assert_equal(first_mismatch[width](x, y).or_else(-1), first)
    assert_equal(last_mismatch[width](x, y).or_else(-1), last)
    var iterations = 65536 if pattern == 1 else max(4, min(65536, 1048576 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            var a = black_box(x)
            var b = black_box(y)
            checksum += first_mismatch[width](a, b).or_else(-1)
            checksum += last_mismatch[width](a, b).or_else(-1)
        var elapsed = perf_counter_ns() - start
        report(
            label,
            n,
            "scalar" if width == 1 else "native",
            sample,
            iterations,
            elapsed,
            checksum,
        )


def _two_scans(data: ImmSpan[Int, _]) -> Tuple[Int, Int]:
    var lo = 0
    var hi = 0
    for i in range(1, len(data)):
        if data[i] < data[lo]:
            lo = i
    for i in range(1, len(data)):
        if data[i] >= data[hi]:
            hi = i
    return (lo, hi)


def _extrema(n: Int, pattern: Int, label: StringSpan) raises:
    var data = List[Int](capacity=n)
    var state = UInt64(20261222)
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        if pattern == 0:
            data.append(7)
        elif pattern == 1:
            data.append(i)
        elif pattern == 2:
            data.append(n - i)
        else:
            data.append(Int(state >> 56))
    var view = Span(data)
    var expected = _two_scans(view)
    assert_equal(minmax_indices(view).value(), expected)

    def separate(i: Int) {view} -> Int:
        var (a, b) = _two_scans(black_box(view))
        return 3 * a + b

    def paired(i: Int) {view} -> Int:
        var (a, b) = minmax_indices(black_box(view)).value()
        return 3 * a + b

    var iterations = max(4, min(65536, 262144 // n))
    measure(label, n, "two", iterations, separate)
    measure(label, n, "scalar", iterations, paired)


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
    for n in [3, 17, 33, 65, 257, 4099, 65539, 1048579]:
        comptime for width in [1, simd_width_of[UInt8]()]:
            _mismatch[width](n, 0, "equal")
            _mismatch[width](n, 1, "ends")
            _mismatch[width](n, 2, "middle")
    for n in [2, 17, 256, 4099, 65539]:
        _extrema(n, 0, "tied")
        _extrema(n, 1, "increasing")
        _extrema(n, 2, "decreasing")
        _extrema(n, 3, "mixed")
