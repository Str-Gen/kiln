"""Exact 128-bit prefixes including overflow and unaligned separators."""

from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import bitcast
from datastructures import parse_integer, IntegerTextError, BigInt
from wide_text_model import as_big, draw


def _check[d: DType, //](x: Scalar[d], base: Int, pad: Int) raises:
    var model = as_big(x)
    var text = model.magnitude().to_string(base)
    if pad & 1:
        text = text.upper()
    var sign = String("-" if x < 0 else "")
    var start = pad % 33
    var digits = sign + String("0") * pad + text
    var token = String("*") * start + digits + "!tail"
    var bytes = token.as_bytes()[start:]
    comptime for w in [1, 8, 16, 32]:
        var (y, n) = parse_integer[d, w](bytes, base)
        assert_equal(y, x)
        assert_equal(n, digits.byte_length())
        var (z, k) = parse_integer[d, w](bytes[:n], base)
        assert_equal(z, x)
        assert_equal(k, n)
    assert_equal(BigInt.parse(digits, base), model)


def test_values_in_every_base() raises:
    var s = UInt64(20261230)
    for base in range(2, 37):
        comptime for d in [DType.int128, DType.uint128]:
            comptime T = Scalar[d]
            for x in [
                T.min,
                T.min + 1,
                T(0),
                T(1),
                T.max - 1,
                T.max,
                T(UInt64.max),
            ]:
                _check(x, base, base % 8)
            for i in range(34):
                _check(bitcast[d](draw(s)), base, i)


def _overflow[d: DType](number: BigInt, base: Int) raises:
    var text = number.to_string(base)
    for n in [0, 1, 7, 8, 15, 16, 31, 32, 63]:
        var digit = text + String("0") * n
        var token = String("~") + digit + "!0000000000"
        comptime for w in [1, 8, 16, 32]:
            with assert_raises(
                error=IntegerTextError.out_of_range(digit.byte_length())
            ):
                _ = parse_integer[d, w](token.as_bytes()[1:], base)


def test_exact_overflow_and_consumed_length() raises:
    for base in range(2, 37):
        _overflow[.uint128](BigInt(1) << 128, base)
        _overflow[.int128](BigInt(1) << 127, base)
        _overflow[.int128](-(BigInt(1) << 127) - BigInt(1), base)
    # Product already out of range, then well-formed zeros beyond any block.
    var digits = List[UInt8](length=65539, fill=48)
    digits[0] = 45
    digits[65537] = 49
    digits[65538] = 255
    comptime for w in [1, 8, 16, 32]:
        assert_equal(parse_integer[.int128, w](digits), (Int128(-1), 65538))
        digits[1] = 57
        with assert_raises(error=IntegerTextError.out_of_range(65538)):
            _ = parse_integer[.int128, w](digits)
        digits[1] = 48


def test_sign_syntax_and_precedence() raises:
    for s in ["", "-", "+1", "--2", " 3", "π", "\0", "-+1"]:
        with assert_raises(error=IntegerTextError.invalid_syntax()):
            _ = parse_integer[.int128, 8](StringSpan(s).as_bytes(), 36)
    for s in ["-0", "-1", "+1", "\t0"]:
        with assert_raises(error=IntegerTextError.invalid_syntax()):
            _ = parse_integer[.uint128, 32](StringSpan(s).as_bytes())
    for b in [Int.min, -2, 0, 1, 37, Int.max]:
        with assert_raises(error=IntegerTextError.invalid_base()):
            _ = parse_integer[.uint128](StringSpan("").as_bytes(), b)
    assert_equal(
        parse_integer[.int128](StringSpan("-0.5").as_bytes()), (Int128(0), 2)
    )
    assert_equal(
        parse_integer[.uint128, 16](StringSpan("0xFF").as_bytes(), 16),
        (UInt128(0), 1),
    )


def test_atol_and_narrow_overlap() raises:
    for base in range(2, 37):
        for v in [-987654321, -10, -1, 0, 9, 10, 987654321]:
            var text = BigInt(v).to_string(base)
            var (wide, n) = parse_integer[.int128, 32](text.as_bytes(), base)
            var (small, m) = parse_integer[.int64](text.as_bytes(), base)
            assert_equal(Int(wide), atol(text, base))
            assert_equal(wide, Int128(small))
            assert_equal(n, m)
            if v >= 0:
                assert_equal(
                    parse_integer[.uint128, 16](text.as_bytes(), base),
                    (UInt128(v), m),
                )


def test_all_delimiter_bytes_and_positions() raises:
    var data = List[UInt8](length=260, fill=48)
    for i in range(1, 130):
        var c = UInt8(255 - i)
        data[i] = c
        comptime for w in [1, 8, 16, 32]:
            assert_equal(
                parse_integer[.uint128, w](Span(data), 10), (UInt128(0), i)
            )
        data[i] = 48
    for i in range(256):
        if 48 <= i <= 57:
            continue
        data[19] = UInt8(i)
        assert_equal(
            parse_integer[.uint128, 32](Span(data), 10), (UInt128(0), 19)
        )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
