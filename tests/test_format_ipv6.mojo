from std.collections import Span
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import IPv6Address, IPAddressError


def _check(text: StringSpan, expected: StringSpan) raises:
    var a = IPv6Address.parse(text)
    assert_equal(String(a), String(expected))
    var n = expected.byte_length()
    for k in range(41):
        var data = List[UInt8](length=42, fill=89)
        if k < n:
            with assert_raises(error=IPAddressError.output_full(n)):
                _ = a.format_to(Span(data)[1 : k + 1])
            for c in data:
                assert_equal(c, 89)
        else:
            assert_equal(a.format_to(Span(data)[1 : k + 1]), n)
            assert_equal(String(from_utf8=data[1 : n + 1]), String(expected))
            assert_equal(data[n + 1], 89)
            assert_equal(data[0], 89)


def test_first_longest_gap() raises:
    _check("0:0:0:0:0:0:0:0", "::")
    _check("0:0:0:0:0:0:0:1", "::1")
    _check("1:0:0:2:0:0:3:4", "1::2:0:0:3:4")
    _check("1:0:2:3:4:5:6:7", "1::2:3:4:5:6:7")
    _check("1:0:2:3:4:5:0:0", "1:0:2:3:4:5::")
    _check("0:1:2:3:4:5:6:7", "::1:2:3:4:5:6:7")
    _check("::FFFF:c000:201", "::ffff:192.0.2.1")
    _check("::192.0.2.1", "::c000:201")
    _check(
        "ABCD:ffff:ffff:ffff:ffff:ffff:ffff:ffff",
        "abcd:ffff:ffff:ffff:ffff:ffff:ffff:ffff",
    )


def test_all_zero_word_masks() raises:
    for mask in range(256):
        var raw = SIMD[.uint8, 16](0)
        for i in range(8):
            if (mask >> i) & 1:
                raw[2 * i + 1] = UInt8(i + 1)
        var a = IPv6Address(raw)
        assert_equal(IPv6Address.parse(String(a)), a)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
