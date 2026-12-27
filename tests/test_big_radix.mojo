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


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
