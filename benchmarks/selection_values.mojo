"""Scalar and SIMD selection on unaligned Int spans."""

from std.benchmark import black_box, keep
from std.math import clamp
from std.sys import simd_width_of
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import nth_element
from timing import header, report


def _bench[
    width: Int
](
    data: List[Int], expected: List[Int], label: StringSpan, name: StringSpan
) raises:
    var n = len(data)
    var iters = clamp(262144 // n, 1, 8192)
    var batch = List[Int](capacity=n * iters + 1)
    var rank = n // 2
    batch.append(77)
    batch.extend(Span(data))
    nth_element[width=width](Span(batch)[1:], rank)
    assert_equal(batch[0], 77)
    assert_equal(batch[rank + 1], expected[rank])
    var output = Span(batch)[1 : n + 1]
    var pivot = output[rank]
    for i in range(rank):
        assert_true(output[i] <= pivot)
    for i in range(rank + 1, n):
        assert_true(output[i] >= pivot)
    sort[stable=True](output)
    for i in range(n):
        assert_equal(output[i], expected[i])

    for sample in range(-2, 7):
        batch.clear()
        batch.append(77)
        for _ in range(iters):
            batch.extend(Span(data))
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iters):
            var part = Span(batch)[i * n + 1 : (i + 1) * n + 1]
            nth_element[width=width](black_box(part), rank)
            keep(part)
            checksum += part[rank]
        var elapsed = perf_counter_ns() - start
        assert_equal(checksum, expected[rank] * iters)
        report(label, n, name, sample, iters, elapsed, checksum)


def main() raises:
    header()
    for n in [17, 257, 65539, 1048579]:
        for mode in range(5):
            var data = List[Int](capacity=n)
            var state = UInt64(20261221)
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var key = Int(state >> 32) - 2147483648
                if mode == 1:
                    key %= 7
                if mode == 2:
                    key = i
                if mode == 3:
                    key = n - i
                if mode == 4:
                    key = min(i, n - 1 - i)
                data.append(key)
            var expected = data.copy()
            sort[stable=True](expected)
            var label = ["uniform", "few", "sorted", "reverse", "pipe"][mode]
            _bench[1](data, expected, label, "scalar")
            _bench[2](data, expected, label, "w2")
            _bench[4](data, expected, label, "w4")
            _bench[simd_width_of[Int]()](data, expected, label, "native")
