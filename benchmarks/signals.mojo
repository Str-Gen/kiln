"""Checked scalar signal kernels on complete and chunked inputs."""

from std.math import sqrt
from std.testing import assert_equal, assert_true
from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import (
    RationalResampler,
    short_time_features,
    normalized_cross_correlation,
    FIRFilter,
)
from timing import header, report


def _samples(n: Int, v: Int) -> List[Float64]:
    var x = List[Float64](capacity=n)
    for i in range(n):
        x.append(Float64((17 * i + 5 * v) % 19 - 9) / 8)
    return x^


def _measure(
    label: StringSpan,
    n: Int,
    variant: StringSpan,
    turns: Int,
    operation: Some[def(Int) raises -> Int],
) raises:
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for i in range(turns):
            check += operation(i % 2)
        report(
            label, n, variant, sample, turns, perf_counter_ns() - start, check
        )


def _score(y: List[Float64]) -> Int:
    keep(y)
    if len(y) == 0:
        return 0
    return len(y) + Int(64 * (y[0] + y[len(y) - 1]))


def _scatter(padded: List[Float64], h: List[Float64]) -> List[Float64]:
    var y = List[Float64](length=len(padded), fill=0)
    for i in range(len(padded)):
        for j in range(min(len(h), len(padded) - i)):
            y[i + j] += padded[i] * h[j]
    return y^


def _build_fir(m: Int) raises:
    var h = _samples(m, 1)
    var history = _samples(max(m - 1, 0), 2)
    var f = FIRFilter(h, history)
    assert_equal(len(f), m)
    assert_equal(f.history(), history)

    def construct(v: Int) raises {h, history} -> Int:
        keep(h)
        var state = FIRFilter(h, history)
        keep(state)
        return len(state)

    _measure("fir-build", m, "scalar", 4096, construct)


def _pieces(mut f: FIRFilter, x: List[Float64]) raises -> List[Float64]:
    var y = List[Float64](capacity=len(x))
    for start in range(0, len(x), 31):
        y.extend(f.feed(x[start : min(start + 31, len(x))]))
    return y^


def _fir(n: Int, m: Int, label: StringSpan) raises:
    var h = _samples(m, 1)
    var d = max(m - 1, 0)
    var history = _samples(d, 2)
    var xs = List[List[Float64]]()
    var f = FIRFilter(h, history)
    for v in range(2):
        xs.append(_samples(n, 3 + v))
        var padded = history.copy()
        padded.extend(Span(xs[v]))
        var reference = _scatter(padded, h)
        var expected = List[Float64]()
        expected.extend(reference[d:])
        f.reset(history)
        assert_equal(f.feed(xs[v]), expected)
        f.reset(history)
        assert_equal(_pieces(f, xs[v]), expected)
    var turns = max(2, min(4096, 262144 // (n * max(1, m))))
    for chunked in [False, True]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            if chunked:
                for i in range(turns):
                    f.reset(history)
                    check += _score(_pieces(f, xs[i % 2]))
            else:
                for i in range(turns):
                    f.reset(history)
                    check += _score(f.feed(xs[i % 2]))
            var elapsed = perf_counter_ns() - start
            if chunked:
                report(label, n, "chunk", sample, turns, elapsed, check)
            else:
                report(label, n, "scalar", sample, turns, elapsed, check)


def _correlation(n: Int, width: Int, label: StringSpan) raises:
    var inputs = List[List[Float64]]()
    var h = _samples(width, 1)
    for v in range(2):
        inputs.append(_samples(n, 3 + v))
        for centered in [False, True]:
            var scores = normalized_cross_correlation(
                inputs[v], h, centered=centered
            )
            assert_equal(len(scores), max(0, n - width + 1))
            for lag in range(len(scores)):
                var a = Float64(0)
                var b = Float64(0)
                var aa = Float64(0)
                var bb = Float64(0)
                var ab = Float64(0)
                for j in range(width):
                    var x = inputs[v][lag + j]
                    a += x
                    b += h[j]
                    aa += x * x
                    bb += h[j] * h[j]
                    ab += x * h[j]
                if centered:
                    aa = Float64(width) * aa - a * a
                    bb = Float64(width) * bb - b * b
                    ab = Float64(width) * ab - a * b
                var expected = Float64(0)
                if aa and bb:
                    expected = ab / sqrt(aa * bb)
                assert_true(abs(scores[lag] - expected) < 1e-13)

    def cosine(v: Int) raises {inputs, h} -> Int:
        return _score(normalized_cross_correlation(inputs[v], h))

    def pearson(v: Int) raises {inputs, h} -> Int:
        return _score(normalized_cross_correlation(inputs[v], h, centered=True))

    var turns = max(2, min(4096, 65536 // (n * width)))
    _measure(label, n, "cosine", turns, cosine)
    _measure(label, n, "centered", turns, pearson)


def _frames(n: Int, width: Int, hop: Int, label: StringSpan) raises:
    var inputs = List[List[Float64]]()
    for v in range(2):
        inputs.append(_samples(n, 3 + v))
        var frames = short_time_features(inputs[v], width, hop)
        assert_equal(len(frames), 1 + (n - 1) // hop)
        for k in range(len(frames)):
            var first = k * hop
            var stop = min(n, first + width)
            var energy = Float64(0)
            var signs = List[Bool]()
            for i in range(first, stop):
                var x = inputs[v][i]
                energy += x * x
                if x:
                    signs.append(x < 0)
            var changes = 0
            for i in range(1, len(signs)):
                changes += Int(signs[i] != signs[i - 1])
            assert_equal(frames[k].start, first)
            assert_equal(frames[k].length, stop - first)
            assert_equal(frames[k].energy, energy)
            assert_equal(frames[k].zero_crossings, changes)
            assert_equal(
                frames[k].zero_crossing_rate,
                Float64(changes) / Float64(max(1, stop - first - 1)),
            )

    def compute(v: Int) raises {inputs, width, hop} -> Int:
        var frames = short_time_features(inputs[v], width, hop)
        keep(frames)
        return (
            len(frames)
            + frames[0].zero_crossings
            + Int(64 * frames[len(frames) - 1].energy)
        )

    _measure(label, n, "clip", max(2, min(4096, 65536 // n)), compute)


def _rate(n: Int, up: Int, down: Int, label: StringSpan) raises:
    var h = _samples(31, 1)
    var d = (len(h) - 1) // up
    var history = _samples(d, 2)
    var bank = List[List[Float64]]()
    for p in range(up):
        var row = List[Float64]()
        for j in range(p, len(h), up):
            row.append(h[j])
        bank.append(row^)
    var inputs = List[List[Float64]]()
    var converter = RationalResampler(bank, down, history)
    for v in range(2):
        inputs.append(_samples(n, 3 + v))
        var expanded = List[Float64](length=(n + d) * up, fill=0)
        for i in range(d):
            expanded[i * up] = history[i]
        for i in range(n):
            expanded[(i + d) * up] = inputs[v][i]
        var direct = _scatter(expanded, h)
        var expected = List[Float64]()
        for j in range(d * up, len(direct), down):
            expected.append(direct[j])
        for batch in [1, 31, 1024, n]:
            converter.reset(history)
            var y = List[Float64]()
            for i in range(0, n, batch):
                y.extend(converter.feed(inputs[v][i : min(n, i + batch)]))
            assert_equal(y, expected)
            assert_equal(converter.until_next(), len(y) * down - n * up)
            for i in range(d):
                assert_equal(converter.history()[i], expanded[(i + n) * up])
    var turns = max(2, min(4096, 32768 // n))
    for batch in [1, 31, 1024, n]:
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for v in range(turns):
                converter.reset(history)
                var out_values = List[Float64](
                    capacity=(n * up + down - 1) // down
                )
                for i in range(0, n, batch):
                    out_values.extend(
                        converter.feed(inputs[v % 2][i : min(n, i + batch)])
                    )
                check += _score(out_values) + converter.until_next()
            var elapsed = perf_counter_ns() - start
            if batch == 1:
                report(label, n, "one", sample, turns, elapsed, check)
            elif batch == 31:
                report(label, n, "small", sample, turns, elapsed, check)
            elif batch == 1024:
                report(label, n, "large", sample, turns, elapsed, check)
            else:
                report(label, n, "whole", sample, turns, elapsed, check)


def main() raises:
    header()
    for taps in [0, 3, 17, 65]:
        _build_fir(taps)
    for n in [1, 31, 257, 4097, 65539]:
        _fir(n, 0, "fir-zero")
        _fir(n, 3, "fir-short")
        _fir(n, 17, "fir-medium")
        _fir(n, 65, "fir-long")
        _correlation(n, 3, "xcorr-short")
        _correlation(n, 31, "xcorr-long")
        _frames(n, 16, 16, "frames-disjoint")
        _frames(n, 64, 16, "frames-overlap")
        _frames(n, 64, 1, "frames-dense")
        if n >= 257:
            _rate(n, 2, 3, "rate-down")
            _rate(n, 5, 2, "rate-up")
            _rate(n, 4, 6, "rate-common")
