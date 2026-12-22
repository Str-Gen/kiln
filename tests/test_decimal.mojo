"""Independent base-10 construction of exact dyadics and rounding boundaries."""

from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures.decimal import _parse_decimal
from datastructures import DecimalError, parse_decimal


def _parsed(text: StringSpan, bits: UInt64, consumed: Int = -1) raises:
    var (value, n) = parse_decimal(text.as_bytes())
    assert_equal(n, text.byte_length() if consumed < 0 else consumed)
    assert_equal(bitcast[.uint64](value), bits)


def test_decimal_prefix_grammar_and_sign() raises:
    for text in [
        "",
        "+1",
        "+",
        "-",
        "-.",
        ".",
        ".e1",
        " 12",
        "NaN",
        "inf",
        "a",
        "\0",
        "é",
    ]:
        with assert_raises(error=DecimalError.invalid_syntax()):
            _ = parse_decimal(StringSpan(text).as_bytes())
    _parsed("-.125E+2|", bitcast[.uint64](Float64(-12.5)), 8)
    _parsed("1e-", bitcast[.uint64](Float64(1)), 1)
    _parsed("2.E+x", bitcast[.uint64](Float64(2)), 2)
    _parsed("00.25E1e2", bitcast[.uint64](Float64(2.5)), 7)
    _parsed(".1.2", bitcast[.uint64](Float64(0.1)), 2)
    _parsed("0x10", 0, 1)
    _parsed("-0.00e999999999999999999999999999", UInt64(1) << 63)
    _parsed("-.0", UInt64(1) << 63)
    _parsed("-0e-000", UInt64(1) << 63)
    _parsed("0\0", 0, 1)
    var raw: List[UInt8] = [255, 51, 46, 49, 255]
    var (v, n) = parse_decimal(Span(raw)[1:])
    assert_equal(n, 3)
    assert_equal(v, Float64(3.1))
    assert_equal(raw, [255, 51, 46, 49, 255])


def test_decimal_range_and_unbounded_exponents() raises:
    for text in [
        "1e309",
        "-1.7976931348623159e308",
        "1e-324",
        "-2.47e-324",
        "1e-99999999999999999999",
        "2e18446744073709551616",
    ]:
        var bytes = String(text) + ",tail"
        with assert_raises(
            error=DecimalError.out_of_range(bytes.byte_length() - 5)
        ):
            _ = parse_decimal(bytes.as_bytes())
    _parsed("1.7976931348623157e308", 0x7FEFFFFFFFFFFFFF)
    _parsed("1.7976931348623158e308", 0x7FEFFFFFFFFFFFFF)
    _parsed("2.4703282292062328e-324", 1)
    _parsed("-5e-324", 0x8000000000000001)
    _parsed("2.2250738585072014e-308", UInt64(1) << 52)
    var zeros = String("0") * 8193
    _parsed(String("0.") + zeros + "1e8194", 0x3FF0000000000000)
    _parsed(String("1") + zeros + "e-8193", 0x3FF0000000000000)
    _parsed(String("10e-") + zeros + "1", 0x3FF0000000000000)
    var midpoint = String(
        "1.00000000000000011102230246251565404236316680908203125"
    )
    _parsed(midpoint + zeros, 0x3FF0000000000000)
    _parsed(midpoint + zeros + "1", 0x3FF0000000000001)


def _decimal_scale(mut digits: List[Int], factor: Int):
    # Independent grade-school multiplication in base ten, low digit first.
    var carry = 0
    for i in range(len(digits)):
        var v = digits[i] * factor + carry
        digits[i] = v % 10
        carry = v // 10
    if carry:
        digits.append(carry)


def _decimal_text(digits: List[Int], scale: Int) raises -> String:
    var text = List[UInt8]()
    for i in range(len(digits)):
        text.append(UInt8(48 + digits[len(digits) - i - 1]))
    return String(from_utf8=Span(text)) + "e-" + String(scale)


def test_decimal_all_binary_powers() raises:
    var digits: List[Int] = [1]
    for e in range(1024):
        _parsed(_decimal_text(digits, 0), UInt64(e + 1023) << 52)
        _decimal_scale(digits, 2)
    digits = [1]
    for e in range(1, 1075):
        _decimal_scale(digits, 5)
        var bits = UInt64(1023 - e) << 52 if e <= 1022 else UInt64(1) << UInt64(
            1074 - e
        )
        _parsed(_decimal_text(digits, e), bits)


def _check_midpoint(lower: UInt64) raises:
    var field = Int(lower >> 52)
    var mantissa = Int(lower & 0xFFFFFFFFFFFFF)
    if field:
        mantissa += 1 << 52
    var e = max(1, field) - 1076
    var odd = mantissa * 2 + 1
    var digits = List[Int]()
    while odd:
        digits.append(odd % 10)
        odd //= 10
    for _ in range(abs(e)):
        _decimal_scale(digits, 2 if e >= 0 else 5)
    # Exact midpoint and adjacent decimals one tenth of the last place away.
    _decimal_scale(digits, 10)
    for delta in [-1, 0, 1]:
        var d = digits.copy()
        if delta < 0:
            var i = 0
            while d[i] == 0:
                d[i] = 9
                i += 1
            d[i] -= 1
        else:
            d[0] += delta
        var expected = lower + UInt64(
            delta > 0 or (delta == 0 and (lower & 1) == 1)
        )
        var text = _decimal_text(d, max(0, -e) + 1)
        if expected == 0 or expected == 0x7FF0000000000000:
            with assert_raises(
                error=DecimalError.out_of_range(text.byte_length())
            ):
                _ = parse_decimal(text.as_bytes())
        else:
            _parsed(text, expected)


def test_decimal_ties_even_and_subnormal_carry() raises:
    for field in [
        0,
        1,
        2,
        511,
        969,
        1022,
        1023,
        1024,
        1074,
        1075,
        1076,
        1536,
        2045,
        2046,
    ]:
        for fraction in [
            0,
            1,
            2,
            17,
            0xAAAAAAAAAAAAA,
            0xFFFFFFFFFFFFE,
            0xFFFFFFFFFFFFF,
        ]:
            _check_midpoint((UInt64(field) << 52) + UInt64(fraction))


def test_decimal_pinned_atof_overlap() raises:
    var state = UInt64(20261222)
    for i in range(4096):
        state = state * 6364136223846793005 + 1442695040888963407
        var text = String(state) + "e" + String((i * 71) % 601 - 315)
        if i % 2:
            var signed = String("-") + text
            text = signed^
        _parsed(text, bitcast[.uint64](atof(text)))


def test_decimal_short_path_and_granularity() raises:
    for m in [
        0,
        1,
        7,
        10,
        99,
        10001,
        1234567,
        9007199254740991,
        9007199254740992,
        9007199254740993,
    ]:
        for e in range(-23, 24):
            var text = String(m) + "e" + String(e)
            var (exact, n) = _parse_decimal[False](text.as_bytes())
            assert_equal(n, text.byte_length())
            _parsed(text, bitcast[.uint64](exact))
            assert_equal(bitcast[.uint64](exact), bitcast[.uint64](atof(text)))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
