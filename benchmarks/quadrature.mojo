"""Validate complete integrals on untimed data before measuring a batch."""

from std.benchmark import keep, black_box
from std.math import exp
from std.memory import bitcast
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import gauss_legendre, composite_trapezoid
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


def _windows() -> List[Tuple[Float64, Float64]]:
    var state = UInt64(20261222)
    var bounds = List[Tuple[Float64, Float64]](capacity=256)
    for _ in range(256):
        state = state * 6364136223846793005 + 1442695040888963407
        var a = Float64(Int(state >> 56) - 128) / 64
        var w = Float64(1 + Int(UInt32(state)) % 8) / 16
        bounds.append((a, a + w))
    return bounds^


def _quadratic(x: Float64) -> Float64:
    return x * x + 2 * x + 3


def _exp_value(x: Float64) -> Float64:
    return exp(x)


def _gaussian[order: Int](bounds: List[Tuple[Float64, Float64]]) raises:
    for pair in bounds:
        var (a, b) = pair
        var w = b - a
        var integral = w * ((a * a + a * b + b * b) / 3 + a + b + 3)
        var q = gauss_legendre[order](_quadratic, a, b)
        assert_true(abs(q - integral) <= 2e-14)
        var e = gauss_legendre[order](_exp_value, a, b)
        var error = 2 * w * exp(b)
        for j in range(1, 2 * order + 1):
            error *= w / (2 * Float64(j))
        assert_true(abs(e - (exp(b) - exp(a))) <= error + 2e-14)
    var queries = 256 * (128 // order)
    comptime for exponential in [False, True]:
        for sample in range(-2, 7):
            var checksum = 0
            var start = perf_counter_ns()
            for i in range(queries):
                var (a, b) = black_box(bounds[i % 256])
                var value: Float64
                comptime if exponential:
                    value = gauss_legendre[order](_exp_value, a, b)
                else:
                    value = gauss_legendre[order](_quadratic, a, b)
                keep(value)
                checksum += Int(value * 65536 + 0.5)
            var elapsed = perf_counter_ns() - start
            report(
                "gauss-exp" if exponential else "gauss-polynomial",
                order,
                "scalar",
                sample,
                queries,
                elapsed,
                checksum,
            )


def main() raises:
    header()
    for n in [2, 17, 257, 4097, 65537]:
        _trapezoids(n, 0, "trapezoid-path")
        _trapezoids(n, 1, "trapezoid-backtrack")
        _trapezoids(n, 2, "trapezoid-cancel")
    var bounds = _windows()
    comptime for order in [2, 4, 8, 16]:
        _gaussian[order](bounds)
