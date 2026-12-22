"""Time verified numerical operations on deterministic fixtures."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep
from std.time import perf_counter_ns
from datastructures import (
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


def main() raises:
    header()
    for n in [1, 17, 257, 4097, 65539]:
        _sums(n, False, "sum-small")
        _sums(n, True, "sum-cancel")
