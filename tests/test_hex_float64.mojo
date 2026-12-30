from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import bitcast
from datastructures import hex_float_string, HexFloatError
from hex_float_model import check


def _expect(word: UInt64, s: String) raises:
    var value = bitcast[.float64](word)
    assert_equal(hex_float_string(value), s)
    assert_equal(hex_float_string[8, True](value), s.upper())


def test_binary64_extremes() raises:
    _expect(UInt64(0), String("0p+0"))
    _expect(0x8000000000000000, "-0p+0")
    _expect(1, "0.0000000000001p-1022")
    _expect(0x8000000000000001, "-0.0000000000001p-1022")
    _expect(0x000FFFFFFFFFFFFF, "0.fffffffffffffp-1022")
    _expect(0x0010000000000000, "1p-1022")
    _expect(0x3FEFFFFFFFFFFFFF, "1.fffffffffffffp-1")
    _expect(0x3FF0000000000000, "1p+0")
    _expect(0x3FF0000000000001, "1.0000000000001p+0")
    _expect(0xFFEFFFFFFFFFFFFF, "-1.fffffffffffffp+1023")


def test_binary64_exponent_fields() raises:
    for exponent in range(2047):
        var bits = UInt64(exponent) << 52
        check(bitcast[.float64](bits))
        check(bitcast[.float64](bits | 0x800FFFFFFFFFFFFF))
        check(bitcast[.float64](bits | 0x0A0B0C0D0E0F0))
    for k in range(52):
        check(bitcast[.float64](UInt64(1) << UInt64(k)))
        check(bitcast[.float64](0x3FF0000000000000 | (UInt64(1) << UInt64(k))))


def test_binary64_generated() raises:
    var state = UInt64(20261230)
    for _ in range(8192):
        state = state * 6364136223846793005 + 1442695040888963407
        if state & 0x7FF0000000000000 != 0x7FF0000000000000:
            check(bitcast[.float64](state))


def test_binary64_nonfinite() raises:
    for bits in [
        UInt64(0x7FF0000000000000),
        0xFFF0000000000000,
        0x7FF0000000000001,
        0xFFF8000000000003,
    ]:
        with assert_raises(error=HexFloatError.nonfinite()):
            _ = hex_float_string(bitcast[.float64](bits))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
