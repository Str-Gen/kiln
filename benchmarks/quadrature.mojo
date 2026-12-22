"""Validate complete integrals on untimed data before measuring a batch."""

from std.benchmark import keep, black_box
from std.math import exp, log, sqrt
from std.memory import bitcast
from datastructures.quadrature import _finite_de, _semi_de
from std.testing import assert_equal, assert_true
from std.time import perf_counter_ns
from datastructures import (
    exp_sinh,
    tanh_sinh,
    tanh_sinh_distances,
    QuadratureResult,
    QuadratureStatus,
    gauss_legendre,
    composite_trapezoid,
)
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


def _direct_finite[
    mode: Int
](b: Float64, tol: Float64) raises -> QuadratureResult:
    def f(x: Float64, y: Float64) {b} -> Float64:
        comptime if mode == 0:
            return 1 / sqrt(x)
        elif mode == 1:
            return log(x / b)
        elif mode == 2:
            return 1 / (sqrt(x) * sqrt(y))
        else:
            return exp(-x)

    return _finite_de[mode == 2, False](f, 0, b, 0, tol, 24577)


def _de_finite[mode: Int](b: Float64, tol: Float64) raises -> QuadratureResult:
    comptime if mode == 0:
        return tanh_sinh(
            lambda x: 1 / sqrt(x),
            0,
            b,
            absolute_tolerance=0,
            relative_tolerance=tol,
        )
    elif mode == 1:
        return tanh_sinh(
            lambda x {b}: log(x / b),
            0,
            b,
            absolute_tolerance=0,
            relative_tolerance=tol,
        )
    elif mode == 2:
        return tanh_sinh_distances(
            lambda l, r: 1 / (sqrt(l) * sqrt(r)),
            0,
            b,
            absolute_tolerance=0,
            relative_tolerance=tol,
        )
    else:
        return tanh_sinh(
            lambda x: exp(-x),
            0,
            b,
            absolute_tolerance=0,
            relative_tolerance=tol,
        )


def _tolerance(digits: Int) -> Float64:
    return Float64(1e-6) if digits == 6 else (
        Float64(1e-10) if digits == 10 else Float64(1e-13)
    )


def _finite[mode: Int](digits: Int, name: StringSpan) raises:
    var tol = _tolerance(digits)
    var bounds = List[Float64]()
    for i in range(1, 33):
        var b = Float64(i) / 8
        var q = _de_finite[mode](b, tol)
        assert_equal(q.status, QuadratureStatus.converged)
        var direct = _direct_finite[mode](b, tol)
        assert_equal(q.status, direct.status)
        assert_true(abs(direct.value - q.value) <= tol * abs(q.value))
        var exact: Float64
        comptime if mode == 0:
            exact = 2 * sqrt(b)
        elif mode == 1:
            exact = -b
        elif mode == 2:
            exact = 3.141592653589793
        else:
            exact = 1 - exp(-b)
        assert_true(abs(q.value - exact) <= 4 * tol * abs(exact))
        bounds.append(b)
    comptime for table in [True, False]:
        for sample in range(-2, 7):
            var checksum = 0
            var start = perf_counter_ns()
            for i in range(256):
                var b = black_box(bounds[i % 32])
                var q: QuadratureResult
                comptime if table:
                    q = _de_finite[mode](b, tol)
                else:
                    q = _direct_finite[mode](b, tol)
                keep(q)
                checksum += Int(abs(q.value) * 65536 + 0.5)
            var elapsed = perf_counter_ns() - start
            report(
                name,
                digits,
                "scalar" if table else "direct",
                sample,
                256,
                elapsed,
                checksum,
            )


def _semi[
    mode: Int, table: Bool
](s: Float64, tol: Float64) raises -> QuadratureResult:
    def f(x: Float64) {s} -> Float64:
        comptime if mode == 0:
            return exp(-x / s)
        elif mode == 1:
            return exp(-x / s) / sqrt(x)
        elif mode == 2:
            var y = 1 / (1 + x / s)
            return y * y
        else:
            return exp(x / s)

    var a = Float64(-1 if mode == 3 else 0)
    comptime if table:
        return exp_sinh(
            f,
            a,
            to_left=mode == 3,
            absolute_tolerance=0,
            relative_tolerance=tol,
        )
    else:
        return _semi_de[False](f, a, mode == 3, 1, 0, tol, 24577)


def _infinite[mode: Int](digits: Int, name: StringSpan) raises:
    var tol = _tolerance(digits)
    var inputs = List[Float64]()
    for i in range(1, 33):
        var s = Float64(i) / 8
        var q = _semi[mode, True](s, tol)
        var direct = _semi[mode, False](s, tol)
        assert_equal(q.status, QuadratureStatus.converged)
        assert_equal(q.status, direct.status)
        var exact = s
        comptime if mode == 1:
            exact = sqrt(3.141592653589793 * s)
        elif mode == 3:
            exact = s * exp(-1 / s)
        assert_true(abs(q.value - exact) <= 4 * tol * exact)
        assert_true(abs(direct.value - exact) <= 4 * tol * exact)
        inputs.append(s)
    comptime for table in [True, False]:
        for sample in range(-2, 7):
            var checksum = 0
            var start = perf_counter_ns()
            for i in range(256):
                var q = _semi[mode, table](black_box(inputs[i % 32]), tol)
                keep(q)
                checksum += Int(q.value * 65536 + 0.5)
            var elapsed = perf_counter_ns() - start
            report(
                name,
                digits,
                "scalar" if table else "direct",
                sample,
                256,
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
    for digits in [6, 10, 13]:
        _finite[0](digits, "tanh-root")
        _finite[1](digits, "tanh-log")
        _finite[2](digits, "tanh-beta")
        _finite[3](digits, "tanh-smooth")
        _infinite[0](digits, "expsinh-exp")
        _infinite[1](digits, "expsinh-gamma")
        _infinite[2](digits, "expsinh-rational")
        _infinite[3](digits, "expsinh-left")
