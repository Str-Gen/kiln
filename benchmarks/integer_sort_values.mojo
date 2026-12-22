"""Primitive radix passes. Run with four physical cores available."""

from std.benchmark import black_box, keep
from std.math import clamp
from std.sys import simd_width_of
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import integer_sort
from timing import header, report


def _bench[
    width: Int, workers: Int
](
    data: List[UInt32],
    expected: List[UInt32],
    label: StringSpan,
    name: StringSpan,
) raises:
    var n = len(data)
    var iters = clamp(262144 // n, 1, 8192)
    var batch = data.copy()
    integer_sort[width=width, workers=workers](batch)
    assert_equal(batch, expected)
    batch.reserve(n * iters)
    for sample in range(-2, 7):
        batch.clear()
        for _ in range(iters):
            batch.extend(Span(data))
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iters):
            var values = Span(batch)[i * n : (i + 1) * n]
            integer_sort[width=width, workers=workers](black_box(values))
            keep(values)
            checksum += Int(values[n // 2])
        var elapsed = perf_counter_ns() - start
        report(label, n, name, sample, iters, elapsed, checksum)
        for i in range(n):
            assert_equal(batch[i], expected[i])


def main() raises:
    header()
    comptime width = simd_width_of[UInt32]()
    for n in [17, 65539, 262147, 524303, 1048579, 4194307]:
        for skew in [False, True]:
            var state = UInt64(20261221)
            var data = List[UInt32](capacity=n)
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                data.append(0 if skew and i % 23 else UInt32(state >> 32))
            var expected = data.copy()
            sort(expected)
            var label = "skew" if skew else "uniform"
            _bench[1, 1](data, expected, label, "scalar")
            _bench[width, 1](data, expected, label, "native")
            _bench[1, 2](data, expected, label, "scalar-2")
            _bench[1, 4](data, expected, label, "scalar-4")
            _bench[width, 4](data, expected, label, "native-4")
