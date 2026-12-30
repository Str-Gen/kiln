"""Exact-length, short and guarded destinations for both IEEE layouts."""
from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import bitcast
from datastructures import format_hex_float, HexFloatError
from hex_float_model import model


def _check[
    d: DType, //, w: Int, upper: Bool
](x: Scalar[d], text: StringSpan) raises:
    var n = text.byte_length()
    var bytes = text.as_bytes()
    for cap in range(25):
        var dst = Array[UInt8, 48](fill=0x9D)
        var start = 1 + cap % 16
        var used = -1
        try:
            used = format_hex_float[w, upper](x, Span(dst)[start : start + cap])
        except error:
            if cap >= n or error != HexFloatError.buffer_too_small(n):
                raise Error("wrong error")
        assert_equal(used, n if cap >= n else -1)
        for i in range(len(dst)):
            var expected = UInt8(0x9D)
            if cap >= n and start <= i < start + n:
                expected = bytes[i - start]
            if dst[i] != expected:
                raise Error("wrong output or modified guard")


def _sweep[d: DType](x: Scalar[d]) raises:
    var expected = model(x)
    var upper = expected.upper()
    comptime for w in [1, 4, 8]:
        _check[w, False](x, expected)
        _check[w, True](x, upper)


def test_all_capacities() raises:
    for word in [
        UInt64(0),
        0x8000000000000000,
        1,
        0x8000000000000001,
        0x000FFFFFFFFFFFFF,
        0x3FF0000000000000,
        0xFFEFFFFFFFFFFFFF,
    ]:
        _sweep(bitcast[.float64](word))
    for word in [
        UInt32(0),
        0x80000000,
        1,
        0x80000001,
        0x007FFFFF,
        0x3F800000,
        0xFF7FFFFF,
    ]:
        _sweep(bitcast[.float32](word))
    for k in range(52):
        _sweep(bitcast[.float64](0xBFF0000000000000 | (UInt64(1) << UInt64(k))))
    for k in range(23):
        _sweep(bitcast[.float32](0xBF800000 | (UInt32(1) << UInt32(k))))


def test_generated_finite() raises:
    var state = UInt64(20261230)
    for _ in range(256):
        state = state * 6364136223846793005 + 1442695040888963407
        _sweep(bitcast[.float64](state & 0xFFEFFFFFFFFFFFFF))
        _sweep(bitcast[.float32](UInt32(state) & 0xFF7FFFFF))


def test_nonfinite_precedes_capacity() raises:
    var data = Array[UInt8, 29](fill=203)
    for n in range(30):
        with assert_raises(error=HexFloatError.nonfinite()):
            _ = format_hex_float[8](
                bitcast[.float64](UInt64(0xFFF0000000000000)), Span(data)[:n]
            )
        with assert_raises(error=HexFloatError.nonfinite()):
            _ = format_hex_float[4, True](
                bitcast[.float32](UInt32(0x7F800001)), Span(data)[:n]
            )
    for v in data:
        assert_equal(v, 203)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
