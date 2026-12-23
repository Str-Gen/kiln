"""Time verified numerical operations on deterministic fixtures."""

from std.math import sqrt, hypot, exp
from std.testing import assert_equal, assert_true
from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import (
    central_difference,
    scaled_norm,
    softmax,
    log_sum_exp,
    CompensatedSum,
)
from timing import header, report


def _measure(
    n: Int,
    label: StringSpan,
    a: Some[def() raises -> Int],
    b: Some[def() raises -> Int],
    variant: StringSpan,
) raises:
    assert_equal(a(), b())
    var turns = max(2, min(4096, 65536 // n))
    for mode in range(2):
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            if mode:
                for _ in range(turns):
                    check += b()
            else:
                for _ in range(turns):
                    check += a()
            report(
                label,
                n,
                String(variant) if mode else String("scalar"),
                sample,
                turns,
                perf_counter_ns() - start,
                check,
            )


def _terms(n: Int, cancel: Bool) -> List[Float64]:
    var values = List[Float64]()
    for i in range(n):
        var v = Float64((17 * i) % 19 - 8) / 16
        values.append(Float64(1 << 58) if cancel else v)
        values.append(v)
        values.append(-Float64(1 << 58) if cancel else v)
    return values^


def _sum[chunked: Bool](x: List[Float64]) raises -> Int:
    keep(x)
    var s = CompensatedSum()
    comptime if chunked:
        for i in range(0, len(x), 32):
            var part = CompensatedSum()
            for j in range(i, min(i + 32, len(x))):
                part.add(x[j])
            s.merge(part)
    else:
        for t in x:
            s.add(t)
    return Int(16 * s.value())


def _sums(n: Int, cancel: Bool, label: StringSpan) raises:
    var values = _terms(n, cancel)
    var exact = 0
    for i in range(n):
        exact += ((17 * i) % 19 - 8) * (1 if cancel else 3)
    assert_equal(_sum[False](values), exact)

    def single() raises {values} -> Int:
        return _sum[False](values)

    def chunks() raises {values} -> Int:
        return _sum[True](values)

    _measure(n, label, single, chunks, "chunks")


def _normalize(n: Int, shift: Float64, label: StringSpan) raises:
    var x = List[Float64]()
    for i in range(n):
        x.append(shift + Float64(17 * i % 21 - 10))
    var weights = softmax(x)
    var z = log_sum_exp(x)
    for i in range(n):
        assert_true(abs(weights[i] - exp(x[i] - z)) < 2e-12)

    def direct() raises {x, n} -> Int:
        keep(x)
        var w = softmax(x)
        keep(w)
        return Int((w[0] + w[n - 1]) * 1e6 + 0.5)

    def via_log() raises {x, n} -> Int:
        keep(x)
        var normalizer = log_sum_exp(x)
        var w = List[Float64](capacity=n)
        for t in x:
            w.append(exp(t - normalizer))
        keep(w)
        return Int((w[0] + w[n - 1]) * 1e6 + 0.5)

    _measure(n, label, direct, via_log, "log")


def _norms(n: Int, s: Float64, label: StringSpan) raises:
    var values = List[Float64]()
    var exact = 0
    for i in range(n):
        var m = (i * 17) % 53 - 26
        values.append(s * Float64(m))
        exact += m * m
    assert_true(abs(scaled_norm(values) / s / sqrt(Float64(exact)) - 1) < 1e-14)

    def scaled() raises {values, s} -> Int:
        keep(values)
        var r = scaled_norm(values)
        return Int(r / s * 100 + 0.5)

    def pairs() raises {values, s} -> Int:
        keep(values)
        var r = Float64(0)
        for t in values:
            r = hypot(r, t)
        return Int(r / s * 100 + 0.5)

    _measure(n, label, scaled, pairs, "hypot")


def _cubic(x: Float64) -> Float64:
    return x * x * x - 2 * x + 1


def _slopes(x: List[Float64], h: Float64) raises -> Int:
    keep(x)
    var s = 0
    for t in x:
        var estimate = central_difference(_cubic, t, step=h)
        keep(estimate)
        s += Int(100 * (estimate.value + 3) + 0.5) + estimate.evaluations
    return s


def _derivatives(n: Int, label: StringSpan) raises:
    var x = List[Float64]()
    for i in range(n):
        var t = Float64(i % 65 - 32) / 8
        x.append(t)
        for h in [Float64(0), Float64(1.0 / 65536)]:
            var r = central_difference(_cubic, t, step=h)
            assert_true(abs(r.value - (3 * t * t - 2)) < 1e-8)
            assert_true(r.error >= 0)

    def automatic() raises {x} -> Int:
        return _slopes(x, 0)

    def fixed() raises {x} -> Int:
        return _slopes(x, 1.0 / 65536)

    _measure(n, label, automatic, fixed, "fixed")


def main() raises:
    header()
    for n in [1, 17, 257, 4097, 65539]:
        _sums(n, False, "sum-small")
        _sums(n, True, "sum-cancel")
        _normalize(n, 0, "softmax-base")
        _normalize(n, 10000, "softmax-shift")
        _norms(n, 1, "norm-base")
        _norms(n, 1e200, "norm-large")
        _norms(n, 1e-200, "norm-tiny")
        _derivatives(n, "difference-cubic")
