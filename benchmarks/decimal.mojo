"""Finite decimal workloads with complete byte and value preflight."""

from std.benchmark import black_box, keep
from std.memory import bitcast
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import parse_decimal
from datastructures.decimal import _parse_decimal
from timing import header, report


def _inputs(n: Int, wide: Bool) raises -> List[String]:
    var inputs = List[String]()
    var state = UInt64(20261222)
    for r in range(64):
        var digits = List[UInt8]()
        if r % 2:
            digits.append(45)
        for i in range(n):
            if i == 1:
                digits.append(46)
            state = state * 6364136223846793005 + 1442695040888963407
            var k = Int(state >> 56)
            digits.append(UInt8(49 + k % 9 if i == 0 else 48 + k % 10))
        var e = (r * 179) % 541 - 270 if wide else (r * 13) % 11 - 5
        inputs.append(String(from_utf8=Span(digits)) + "e" + String(e))
    return inputs^


def _parse[path: Int](n: Int, wide: Bool, label: StringSpan) raises:
    var inputs = _inputs(n, wide)
    for text in inputs:
        var (a, k) = parse_decimal(text.as_bytes())
        var (b, j) = _parse_decimal[False](text.as_bytes())
        assert_equal(k, text.byte_length())
        assert_equal(j, k)
        assert_equal(bitcast[.uint64](a), bitcast[.uint64](b))
        assert_equal(bitcast[.uint64](a), bitcast[.uint64](atof(text)))
    var iterations = len(inputs) * max(2, min(32, 128 // n))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            var text = black_box(StringSpan(inputs[i % 64]))
            var value: Float64
            var end: Int
            comptime if path == 0:
                value, end = _parse_decimal[False](text.as_bytes())
            elif path == 1:
                value, end = parse_decimal(text.as_bytes())
            else:
                value = atof(text)
                end = text.byte_length()
            keep(value)
            checksum += Int(bitcast[.uint64](value) & 0xFFFFFF) + end
        var elapsed = perf_counter_ns() - start
        report(
            label,
            n,
            "exact" if path == 0 else ("scalar" if path == 1 else "atof"),
            sample,
            iterations,
            elapsed,
            checksum,
        )


def main() raises:
    header()
    for n in [1, 6, 9, 15, 16, 19, 32, 128, 768, 1025]:
        comptime for path in [0, 1, 2]:
            _parse[path](n, False, "compact")
            _parse[path](n, True, "wide")
