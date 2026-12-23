"""Finite decimal workloads with complete byte and value preflight."""

from std.benchmark import black_box, keep
from std.memory import bitcast
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import format_decimal, parse_decimal
from datastructures.decimal import _parse_decimal, _format_decimal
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


def _values(n: Int, mode: Int) -> List[Float64]:
    var inputs = List[Float64]()
    var state = UInt64(20261222)
    for _ in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var fraction = state & 0x000FFFFFFFFFFFFF
        var sign = state & 0x8000000000000000
        if mode == 0:
            inputs.append(Float64(Int(state >> 32) % 10000001 - 5000000))
        elif mode == 1:
            inputs.append(Float64(Int(state >> 32) % 10000001 - 5000000) / 16)
        elif mode == 2:
            inputs.append(
                bitcast[.float64](sign | 0x3FD0000000000000 | fraction)
            )
        elif mode == 3:
            inputs.append(bitcast[.float64](sign | (fraction | 1)))
        else:
            var bits = state
            if (bits >> 52) & 2047 == 2047:
                bits ^= UInt64(1) << 52
            inputs.append(bitcast[.float64](bits))
    return inputs^


def _format[path: Int](n: Int, mode: Int, label: StringSpan) raises:
    var inputs = _values(n, mode)
    for x in inputs:
        var text = format_decimal(x)
        assert_equal(text, _format_decimal[False](x))
        var (parsed, end) = parse_decimal(text.as_bytes())
        assert_equal(bitcast[.uint64](parsed), bitcast[.uint64](x))
        assert_equal(end, text.byte_length())
        assert_equal(bitcast[.uint64](atof(text)), bitcast[.uint64](x))
        assert_equal(bitcast[.uint64](atof(String(x))), bitcast[.uint64](x))
    var iterations = n * max(1, 1024 // n)
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for i in range(iterations):
            var x = black_box(inputs[i % n])
            var text: String
            comptime if path == 0:
                text = _format_decimal[False](x)
            elif path == 1:
                text = String(x)
            else:
                text = format_decimal(x)
            keep(text.as_bytes())
            checksum += 1 + Int(text.as_bytes()[0] == 45)
        var elapsed = perf_counter_ns() - start
        report(
            label,
            n,
            "interval" if path == 0 else ("string" if path == 1 else "scalar"),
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
    for n in [16, 1024]:
        comptime for path in [0, 1, 2]:
            _format[path](n, 0, "integers")
            _format[path](n, 1, "sixteenths")
            _format[path](n, 2, "fractions")
            _format[path](n, 3, "subnormal")
            _format[path](n, 4, "mixed-bits")
