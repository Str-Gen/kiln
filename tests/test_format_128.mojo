"""Transactional wide writes for all capacities, offsets, bases and widths."""

from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import bitcast
from datastructures import (
    format_integer,
    parse_integer,
    integer_string,
    IntegerTextError,
)
from wide_text_model import as_big, draw


def _sweep[d: DType, //, w: Int, upper: Bool](x: Scalar[d], base: Int) raises:
    var expected = as_big(x).to_string(base)
    comptime if upper:
        expected = expected.upper()
    var n = expected.byte_length()
    var data = Array[UInt8, 168](fill=165)
    var bytes = expected.as_bytes()
    for cap in range(132):
        var start = 1 + (cap + base) % 32
        var got = -1
        try:
            got = format_integer[w, upper](
                x, Span(data)[start : start + cap], base
            )
        except err:
            if cap >= n or err != IntegerTextError.buffer_too_small(n):
                raise Error("wrong capacity error")
        if got != (n if cap >= n else -1):
            raise Error("wrong length")
        for i in range(len(data)):
            var byte = bytes[
                i - start
            ] if cap >= n and start <= i < start + n else UInt8(165)
            if data[i] != byte:
                raise Error("partial write or damaged sentinel")
            data[i] = 165


def test_all_capacities_and_alignments() raises:
    for base in range(2, 37):
        comptime for w in [1, 8, 16, 32]:
            comptime for upper in [False, True]:
                _sweep[w, upper](Int128.min, base)
                _sweep[w, upper](UInt128.max, base)


def test_zero_and_short_outputs() raises:
    _sweep[1, True](Int128(-15), 16)
    _sweep[32, False](UInt128(0), 2)
    _sweep[16, True](Int128(0), 36)
    _sweep[8, False](UInt128(UInt64.max), 10)


def test_round_trips_and_ownership() raises:
    var state = UInt64(20261230)
    var outbuf = Array[UInt8, 164](fill=0)
    for base in range(2, 37):
        for i in range(32):
            comptime for d in [DType.int128, DType.uint128]:
                var x = bitcast[d](draw(state))
                var expected = integer_string(x, base)
                var n = format_integer[32](x, Span(outbuf)[i:], base)
                var token = Span(outbuf)[i : i + n]
                assert_equal(String(unsafe_from_utf8=token), expected)
                assert_equal(parse_integer[d, 16](token, base), (x, n))
                token[0] = 0
                assert_equal(expected, integer_string[8](x, base))


def test_full_word_digits_and_short_leaders() raises:
    for base in [2, 4, 16]:
        for shift in range(64, 128):
            var x = (UInt128(1) << UInt128(shift)) + 15
            var expected = as_big(x).to_string(base)
            comptime for w in [1, 8, 16, 32]:
                var data = Array[UInt8, 132](fill=91)
                var n = format_integer[w](x, Span(data)[1:], base)
                assert_equal(
                    String(unsafe_from_utf8=Span(data)[1 : 1 + n]), expected
                )
                assert_equal(data[0], UInt8(91))
                assert_equal(data[n + 1], UInt8(91))


def test_invalid_base_precedes_capacity() raises:
    var sentinel = Array[UInt8, 3](fill=42)
    for base in [Int.min, -2, 0, 1, 37, Int.max]:
        with assert_raises(error=IntegerTextError.invalid_base()):
            _ = format_integer(Int128.min, Span(sentinel)[1:1], base)
        with assert_raises(error=IntegerTextError.invalid_base()):
            _ = format_integer[16, True](UInt128.max, Span(sentinel), base)
    assert_equal(sentinel, Array[UInt8, 3](fill=42))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
