"""Checked scalar signal kernels on complete and chunked inputs."""

from std.testing import assert_equal
from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import FIRFilter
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


def main() raises:
    header()
    for taps in [0, 3, 17, 65]:
        _build_fir(taps)
    for n in [1, 31, 257, 4097, 65539]:
        _fir(n, 0, "fir-zero")
        _fir(n, 3, "fir-short")
        _fir(n, 17, "fir-medium")
        _fir(n, 65, "fir-long")
