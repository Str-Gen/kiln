from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import integer_field, FormatError


def test_sign_fill_and_width() raises:
    assert_equal(integer_field(Int8(-42), width=6), "   -42")
    assert_equal(integer_field(Int8(-42), width=6, zero_pad=True), "-00042")
    assert_equal(
        integer_field(UInt16(42), width=5, zero_pad=True, show_plus=True),
        "+0042",
    )
    assert_equal(integer_field(UInt8(0), show_plus=True), "+0")
    assert_equal(integer_field(Int32(17), width=1), "17")
    assert_equal(integer_field(Int32(-17), base=2, show_plus=True), "-10001")
    assert_equal(integer_field(Int64.min), String(Int64.min))
    assert_equal(integer_field(UInt64.max), String(UInt64.max))
    assert_equal(integer_field(Int64.min, base=2), "-1" + "0" * 63)
    assert_equal(
        integer_field(UInt64.max, base=16, upper=True), "FFFFFFFFFFFFFFFF"
    )
    assert_equal(integer_field(Int16(-35), base=36, upper=True), "-Z")


def test_all_radices() raises:
    var alphabet = "0123456789abcdefghijklmnopqrstuvwxyz"
    for radix in range(2, 37):
        for i in range(-65, 66):
            var x = abs(i)
            var want = String()
            while True:
                var n = x % radix
                var next = (
                    String(from_utf8=alphabet.as_bytes()[n : n + 1]) + want
                )
                want = next^
                x //= radix
                if x == 0:
                    break
            if i < 0:
                var signed = "-" + want
                want = signed^
            assert_equal(integer_field(i, base=radix), want)


def test_errors_and_limit() raises:
    for base in [0, 1, 37, Int.max]:
        with assert_raises[FormatError]():
            _ = integer_field(3, base=base)
    with assert_raises[FormatError]():
        _ = integer_field(3, width=-1)
    with assert_raises[FormatError]():
        _ = integer_field(3, width=Int.max, limit=80)
    with assert_raises[FormatError]():
        _ = integer_field(-123, limit=3)
    assert_equal(integer_field(-123, limit=4), "-123")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
