"""Exact boundaries and byte-prefix behavior, including the last sticky bit."""
from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import bitcast
from datastructures import parse_hex_float, hex_float_string, HexFloatError


def _check[d: DType](s: StringSpan, bits: UInt64, consumed: Int = -1) raises:
    comptime word = DType.uint32 if d == DType.float32 else DType.uint64
    var expected = s.byte_length() if consumed < 0 else consumed
    var bytes = List[UInt8](capacity=s.byte_length() + 3)
    bytes.append(33)
    for c in s.as_bytes():
        bytes.append(c)
    bytes.append(33)
    bytes.append(33)
    comptime for w in [1, 4, 8]:
        var value, n = parse_hex_float[d, w](Span(bytes)[1 : len(bytes) - 2])
        assert_equal(n, expected)
        assert_equal(UInt64(bitcast[word](value)), bits)


def _range[d: DType](s: StringSpan, consumed: Int = -1) raises:
    var n = s.byte_length() if consumed < 0 else consumed
    comptime for w in [1, 4, 8]:
        with assert_raises(error=HexFloatError.out_of_range(n)):
            _ = parse_hex_float[d, w](s.as_bytes())


def test_syntax_and_consumed_length() raises:
    comptime for d in [DType.float32, DType.float64]:
        comptime for w in [1, 4, 8]:
            for s in [
                "",
                "-",
                "+1",
                "-.",
                "p0",
                " 1",
                "inf",
                "nan",
                "P-1",
                ".p+1",
                "_",
                "é",
            ]:
                with assert_raises(error=HexFloatError.invalid_syntax()):
                    _ = parse_hex_float[d, w](StringSpan(s).as_bytes())
    _check[.float32]("1", 0x3F800000)
    _check[.float32]("A.p-1!", 0x40A00000, 5)
    _check[.float64]("-.8P+1x", 0xBFF0000000000000, 6)
    _check[.float32]("1e+2", 0x41F00000, 2)
    _check[.float64]("0x10", 0, 1)
    _check[.float64]("1.8P-", 0x3FF8000000000000, 3)
    _check[.float32]("-2.p+x", 0xC0000000, 3)
    _check[.float32]("0.1.1", 0x3D800000, 3)
    _check[.float64](
        "-000.000p+9999999999999999999999999999", 0x8000000000000000
    )
    _check[.float32]("1\0f", 0x3F800000, 1)


def test_ties_and_carries() raises:
    _check[.float32]("1.000001p0", 0x3F800000)
    _check[.float32]("1.000003p0", 0x3F800002)
    _check[.float32]("1.ffffffp0", 0x40000000)
    _check[.float32]("-1.fffffefffffffp+127", 0xFF7FFFFF)
    _check[.float64]("1.00000000000008", 0x3FF0000000000000)
    _check[.float64]("1.00000000000018", 0x3FF0000000000002)
    _check[.float64]("-1.fffffffffffff8", 0xC000000000000000)
    _check[.float64]("f.ffffffffffffbp1020", 0x7FEFFFFFFFFFFFFF)
    _range[.float32]("1.ffffffp127")
    _range[.float64]("1.fffffffffffff8P+1023")
    _range[.float64]("-fP+100000,tail", 10)
    _range[.float32]("1p9999999999999999999999999999999999")


def test_underflow_boundaries() raises:
    _check[.float32]("1p-149", 1)
    _check[.float32]("-3p-150", 0x80000002)
    _check[.float32]("7fffff.8p-149", 0x00800000)
    _check[.float64]("1p-1074", 1)
    _check[.float64]("5p-1075", 2)
    _check[.float64]("-3p-1075", 0x8000000000000002)
    _check[.float64]("0.fffffffffffff8p-1022", 0x0010000000000000)
    _range[.float32]("1p-150")
    _range[.float64]("-1p-1075")
    _range[.float64]("-1p-9999999999999999999999999999999")


def test_distant_sticky_and_cancellation() raises:
    var zeros = String()
    for _ in range(4096):
        zeros += "0"
    _check[.float32](String("1.000001", zeros, "1"), 0x3F800001)
    _check[.float64](String("1.00000000000008", zeros, "1"), 0x3FF0000000000001)
    _check[.float64](String("1.00000000000008", zeros), 0x3FF0000000000000)
    _check[.float32](String("-1.", zeros, "1p-150"), 0x80000001)
    _check[.float64](String("1.", zeros, "1p-1075"), 1)
    _check[.float64](String(".000", zeros, "1p16400"), 0x3FF0000000000000)
    _check[.float32](String("1", zeros, "p-16384"), 0x3F800000)
    _range[.float32](String("a", zeros, "P+1"))


def test_finite_round_trips() raises:
    var state = UInt64(20261230)
    for _ in range(8192):
        state = state * 6364136223846793005 + 1442695040888963407
        var short = UInt32(state >> 32)
        if short & 0x7F800000 != 0x7F800000:
            _check[.float32](
                hex_float_string[4, True](bitcast[.float32](short)),
                UInt64(short),
            )
        if state & 0x7FF0000000000000 != 0x7FF0000000000000:
            _check[.float64](
                hex_float_string[8](bitcast[.float64](state)), state
            )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
