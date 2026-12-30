from std.collections import Span
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BigInt, BigIntError


def test_decimal_and_mixed_case() raises:
    assert_equal(BigInt.parse("0"), BigInt())
    assert_equal(BigInt.parse("-00000"), BigInt())
    assert_equal(BigInt.parse("+000101", 2), BigInt(5))
    assert_equal(BigInt.parse("zZ", 36), BigInt(1295))
    var a = BigInt.parse("-100000000000000000000000000000000", 16)
    assert_equal(String(a), "-340282366920938463463374607431768211456")
    assert_equal(a.to_string(2), "-1" + "0" * 128)
    assert_equal(a.to_string(16), "-1" + "0" * 32)
    assert_equal(BigInt.parse("1" + "0" * 2048).to_string(), "1" + "0" * 2048)


def test_canonical_all_bases() raises:
    var seed = UInt64(8391)
    var digits = StringSpan("0123456789abcdefghijklmnopqrstuvwxyz").as_bytes()
    for base in range(2, 37):
        var value = BigInt()
        for _ in range(1, 99):
            seed = seed * UInt64(6364136223846793005) + 1442695040888963407
            var k = Int(seed % UInt64(base))
            value = value * BigInt(base) + BigInt(k)
            var text = value.to_string(base)
            assert_equal(text.as_bytes()[len(text.as_bytes()) - 1], digits[k])
            assert_equal(BigInt.parse(text, base), value)
            assert_equal(BigInt.parse((-value).to_string(base), base), -value)
        assert_equal(BigInt().to_string(base), "0")


def test_full_consumption() raises:
    for text in [
        "",
        "+",
        "-",
        " 2",
        "1 ",
        "1_1",
        "--2",
        "0xff",
        "1.2",
        "₂",
        "2",
        "10x",
    ]:
        with assert_raises[BigIntError]():
            _ = BigInt.parse(text, 2)
    for base in [Int.min, -2, 0, 1, 37, Int.max]:
        with assert_raises[BigIntError]():
            _ = BigInt.parse("1", base)
        with assert_raises[BigIntError]():
            _ = BigInt(7).to_string(base)


def test_decimal_groups_and_long_syntax() raises:
    for size in [1, 9, 10, 18, 19, 20, 37, 38, 39, 57, 80, 257, 1027]:
        var digits = "9" * size
        assert_equal(
            (BigInt.parse(digits) + BigInt(1)).to_string(), "1" + "0" * size
        )
        assert_equal(BigInt.parse("-" + "0" * size), BigInt())
        assert_equal(BigInt.parse("-" + digits).to_string(), "-" + digits)
        with assert_raises[BigIntError]():
            _ = BigInt.parse(digits + "!")
        with assert_raises[BigIntError]():
            _ = BigInt.parse("g" + digits, 16)
    var value = BigInt.from_unsigned(UInt64.max)
    assert_equal((-value).to_string(), "-18446744073709551615")
    assert_equal(BigInt.parse((-value).to_string()), -value)


def digit_text(count: Int, base: Int, kind: Int, mut seed: UInt64) -> String:
    # A leading one, then random digits, zeros, or the largest digit.
    var alphabet = StringSpan("0123456789abcdefghijklmnopqrstuvwxyz").as_bytes()
    var bytes = List[UInt8](capacity=count)
    bytes.append(49)
    for i in range(1, count):
        seed = seed * UInt64(6364136223846793005) + 1442695040888963407
        var digit = Int((seed >> 33) % UInt64(base))
        if kind == 1:
            digit = 0
        elif kind == 2:
            digit = base - 1
        elif kind == 3 and (i // 700) % 2:
            digit = 0
        bytes.append(alphabet[digit])
    return String(unsafe_from_utf8=Span(bytes))


def horner(text: String, base: Int) raises -> BigInt:
    # One digit at a time, independent of any grouping.
    var value = BigInt()
    var radix = BigInt(base)
    for byte in text.as_bytes():
        var digit = Int(byte) - (48 if byte < 58 else 87)
        value = value * radix + BigInt(digit)
    return value^


def test_long_text_in_blocks() raises:
    # Block edges: 512 groups of nine decimal digits when parsing, 256
    # groups of eleven digits in base 7 and of six in base 36.
    var seed = UInt64(1234)
    for base, edge in [(10, 4608), (7, 2816), (36, 1536), (3, 5120)]:
        for count in [edge - 1, edge, edge + 1, 2 * edge, 3 * edge + 5]:
            for kind in range(4):
                var text = digit_text(count, base, kind, seed)
                var value = BigInt.parse(text, base)
                if kind == 3 or count == 2 * edge:
                    assert_equal(value, horner(text, base))
                assert_equal(value.to_string(base), text)
                assert_equal((-value).to_string(base), "-" + text)
                assert_equal(BigInt.parse("0" * edge + text, base), value)
        # The largest digit string is one below a power of the base.
        var nines = digit_text(2 * edge, base, 2, seed)
        var top = BigInt.parse("1" + "0" * (2 * edge), base)
        var first = BigInt.parse(String(nines), base)
        assert_equal(
            first
            + BigInt(base - 2) * BigInt.parse("1" + "0" * (2 * edge - 1), base),
            top - BigInt(1),
        )
        for bad in [0, 1, edge, edge + 1, 2 * edge]:
            var bytes = List[UInt8](length=2 * edge + 1, fill=49)
            bytes[bad] = 33
            with assert_raises[BigIntError]():
                _ = BigInt.parse(StringSpan(unsafe_from_utf8=Span(bytes)), base)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
