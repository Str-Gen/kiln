from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BigInt, Decimal64, Decimal64Error
from decimal64_model import terms, rounded, power10


def test_complete_ascii_decimal() raises:
    for text in [
        "",
        "+",
        ".",
        "+.",
        "e9",
        "e-1",
        "1E",
        "1E+",
        ".e1",
        "1a",
        "1.2.3",
        "1e-2x",
        " 1",
        "1 ",
        "1_1",
        "1\x00",
        "nan",
        "-inf",
        "١",
    ]:
        with assert_raises(error=Decimal64Error.invalid_syntax):
            _ = Decimal64.parse(text)
    terms(Decimal64.parse("+0001.20E+2"), 120, 0)
    terms(Decimal64.parse("-.25"), -25, -2)
    terms(Decimal64.parse("-0.000"), 0, -3)
    terms(Decimal64.parse("38."), 38, 0)
    terms(Decimal64.parse("1.2345678901234565"), 1234567890123456, -15)
    terms(Decimal64.parse("1.2345678901234565001"), 1234567890123457, -15)


def test_long_exponents_and_sticky_digits() raises:
    var zeros = String("0") * 12000
    terms(Decimal64.parse("0." + zeros + "1e12001"), 1, 0)
    terms(Decimal64.parse("25" + zeros + "1e-12400"), 3, -398)
    terms(Decimal64.parse("1e-99" + zeros), 0, -398)
    terms(Decimal64.parse("0e99" + zeros), 0, 369)
    with assert_raises(error=Decimal64Error.overflow):
        _ = Decimal64.parse("-1e99" + zeros)
    with assert_raises(error=Decimal64Error.invalid_syntax):
        _ = Decimal64.parse("-1e99" + zeros + "a")


def test_canonical_text_preserves_terms() raises:
    assert_equal(String(Decimal64.parse("00123.4500")), "123.4500")
    assert_equal(String(Decimal64(1, -6)), "0.000001")
    assert_equal(String(Decimal64(1, -7)), "1e-7")
    assert_equal(String(Decimal64(-120, 3)), "-1.20e5")
    assert_equal(String(Decimal64(0, -2)), "0.00")
    for e in range(-398, 370):
        for c in [0, -1, 500, 13040, -9999999999999999]:
            var x = Decimal64(c, e)
            var y = Decimal64.parse(String(x))
            terms(y, c, e)
    for j in range(-512, 513):
        assert_equal(String(Decimal64(j)), String(j))


def test_powers_of_ten_and_half_units() raises:
    for n in range(1, 45):
        var power = power10(n)
        for offset in [-51, -50, -49, -1, 0, 1, 49, 50, 51]:
            var x = power + BigInt(offset)
            for e in [-436, -417, -400, -15, 21, 305]:
                var value = Decimal64.parse(String(x) + "e" + String(e))
                rounded(value, x, e)
    var longest = Decimal64(-9999999999999999, -21)
    assert_equal(String(longest), "-0.000009999999999999999")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
