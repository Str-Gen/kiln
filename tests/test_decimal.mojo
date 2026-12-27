"""Independent base-10 construction of exact dyadics and rounding boundaries."""

from std.memory import bitcast
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures.decimal import _parse_decimal, _format_decimal
from datastructures import DecimalError, parse_decimal, format_decimal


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


def _digit_count(text: StringSpan) -> Int:
    var count = 0
    var trailing = 0
    for byte in text.as_bytes():
        if byte == 101 or byte == 69:
            break
        if byte >= 48 and byte <= 57:
            if byte != 48:
                trailing = 0
            elif count == 0:
                continue
            else:
                trailing += 1
            count += 1
    return max(1, count - trailing)


def _round_trip(bits: UInt64) raises:
    var x = bitcast[.float64](bits)
    var text = format_decimal(x)
    assert_equal(text, _format_decimal[False](x))
    _parsed(text, bits)
    assert_equal(bitcast[.uint64](atof(text)), bits)
    var std_text = String(x)
    _parsed(std_text, bits)
    assert_equal(_digit_count(text), _digit_count(std_text))


def test_decimal_format_examples_and_nonfinite() raises:
    assert_equal(format_decimal(Float64(0)), "0")
    assert_equal(format_decimal(bitcast[.float64](UInt64(1) << 63)), "-0")
    assert_equal(format_decimal(Float64(100)), "100")
    assert_equal(format_decimal(Float64(1000)), "1e3")
    assert_equal(format_decimal(Float64(-0.01)), "-0.01")
    assert_equal(format_decimal(Float64(-1.25)), "-1.25")
    assert_equal(format_decimal(Float64(0.001)), "1e-3")
    assert_equal(format_decimal(Float64(1.23e30)), "123e28")
    assert_equal(format_decimal(bitcast[.float64](UInt64(1))), "5e-324")
    assert_equal(
        format_decimal(bitcast[.float64](UInt64(0x7FEFFFFFFFFFFFFF))),
        "17976931348623157e292",
    )
    for mag in [
        0x7FF0000000000000,
        0x7FF0000000000001,
        0x7FF8000000000000,
        0x7FFFFFFFFFFFFFFF,
    ]:
        for sign in [0, 1]:
            var bits = UInt64(mag) | (UInt64(sign) << 63)
            with assert_raises(error=DecimalError.nonfinite()):
                _ = format_decimal(bitcast[.float64](bits))


def test_decimal_minimal_digits_grid() raises:
    # Enumerate candidate texts with the pinned parser. Each shorter spelling
    # of a grid value is represented after adjusting the exponent for zeros.
    var minimum = Dict[UInt64, Int]()
    for m in range(1, 1000):
        var size = String(m).byte_length()
        for e in range(-10, 11):
            var key = bitcast[.uint64](atof(String(m) + "e" + String(e)))
            if key not in minimum:
                minimum[key] = size
    for m in range(1, 1000):
        for e in range(-8, 9):
            var x = atof(String(m) + "e" + String(e))
            var bits = bitcast[.uint64](x)
            var text = format_decimal(x)
            _parsed(text, bits)
            assert_equal(_digit_count(text), minimum[bits])


def test_decimal_round_trip_exponents_and_neighbors() raises:
    for field in range(2047):
        var power = UInt64(field) << 52
        for sign in [0, 1]:
            var sign_bit = UInt64(sign) << 63
            if field:
                _round_trip(sign_bit | (power - 1))
            _round_trip(sign_bit | power)
            _round_trip(sign_bit | (power + 1))
    _round_trip(0x7FEFFFFFFFFFFFFF)
    _round_trip(0xFFEFFFFFFFFFFFFF)
    var state = UInt64(20261222)
    for _ in range(16384):
        state = state * 6364136223846793005 + 1442695040888963407
        if (state >> 52) & 2047 != 2047:
            _round_trip(state)


def test_decimal_dyadic_fast_path() raises:
    for m in [
        1,
        3,
        7,
        17,
        125,
        625,
        1234567,
        199999999999999,
        200000000000001,
        999999999999999,
        1000000000000000,
        9007199254740991,
        9007199254740992,
    ]:
        for shift in range(25):
            var x = Float64(m) / Float64(1 << shift)
            _round_trip(bitcast[.uint64](x))
            _round_trip(bitcast[.uint64](-x))


def test_decimal_word_boundary() raises:
    for m in [
        UInt64(1),
        5,
        9007199254740991,
        9007199254740992,
        9007199254740993,
        9007199254740995,
        9999999999999999,
        10000000000000000,
        100000000000000001,
        999999999999999999,
        1000000000000000000,
        9223372036854775807,
        9223372036854775808,
        9999999999999999999,
        10000000000000000000,
    ]:
        for q in range(-28, 29):
            var text = String(t"-{m}e{q}!")
            var (exact, n) = _parse_decimal[False](text.as_bytes())
            var (x, count) = parse_decimal(text.as_bytes())
            assert_equal(bitcast[.uint64](x), bitcast[.uint64](exact))
            assert_equal(count, n)
            assert_equal(n, text.byte_length() - 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
