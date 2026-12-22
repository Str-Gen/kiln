"""Validate complete integrals on untimed data before measuring a batch."""

from std.benchmark import keep, black_box
from std.memory import bitcast
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import composite_trapezoid
from timing import header, report


def _path(
    n: Int, mode: Int, variant: Int
) -> Tuple[List[Float64], List[Float64]]:
    var state = UInt64(20261222 + 17 * variant)
    var x = List[Float64](capacity=n)
    var y = List[Float64](capacity=n)
    var pos = 0
    var high = bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))
    for i in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        if mode == 2:
            x.append(Float64((i + 1) // 2))
            var k = i // 2 % 4
            y.append(
                high if k
                == 0 else (-high if k == 2 else Float64(variant + 1) / 8)
            )
        else:
            var delta = Int((state >> 32) % 8)
            if mode == 1:
                delta = Int((state >> 32) % 17) - 8
            pos += delta
            x.append(Float64(pos) / 4)
            y.append(Float64(Int(state >> 52) - 2048) / 16)
    return x^, y^


def _validate_area(
    x: List[Float64], y: List[Float64], mode: Int, variant: Int
) raises:
    var area = composite_trapezoid(x, y)
    if mode == 2:
        if len(x) == 2:
            assert_equal(area, y[0])
        else:
            assert_equal(area, Float64((len(x) - 1) // 4 * (1 + variant)) / 8)
    else:
        var total = 0
        for i in range(1, len(x)):
            total += Int((x[i] - x[i - 1]) * 4) * Int((y[i] + y[i - 1]) * 16)
        assert_equal(area, Float64(total) / 128)


def _trapezoids(n: Int, mode: Int, label: StringSpan) raises:
    var (x, y) = _path(n, mode, 0)
    var (u, v) = _path(n, mode, 1)
    _validate_area(x, y, mode, 0)
    _validate_area(u, v, mode, 1)
    var iterations = max(2, min(512, 65536 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            var a = Span(x) if i % 2 == 0 else Span(u)
            var b = Span(y) if i % 2 == 0 else Span(v)
            var result = composite_trapezoid(black_box(a), black_box(b))
            keep(result)
            var bits = bitcast[.uint64](result)
            checksum += Int(UInt32(bits) ^ UInt32(bits >> 32))
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def main() raises:
    header()
    for n in [2, 17, 257, 4097, 65537]:
        _trapezoids(n, 0, "trapezoid-path")
        _trapezoids(n, 1, "trapezoid-backtrack")
        _trapezoids(n, 2, "trapezoid-cancel")
