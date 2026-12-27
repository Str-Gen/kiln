from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import IPv4Address, IPAddressError


def test_octets() raises:
    for i in range(256):
        var text = String(i, ".", 255 - i, ".1.0", sep="")
        var a = IPv4Address.parse(text)
        var v = (UInt32(i) << 24) | (UInt32(255 - i) << 16) | 256
        assert_equal(a.value, v)
        assert_equal(String(a), text)
        var data = a.octets()
        assert_equal(data[0], UInt8(i))
        assert_equal(data[1], UInt8(255 - i))
        assert_equal(data[2], UInt8(1))
        assert_equal(data[3], UInt8(0))
        assert_equal(IPv4Address.parse(text.as_bytes()), IPv4Address(v))
    assert_equal(IPv4Address.parse("255.255.255.255").value, UInt32.max)
    assert_equal(IPv4Address.parse("0.0.0.0").value, 0)


def _bad(text: StringSpan, i: Int) raises:
    with assert_raises(error=IPAddressError.invalid(i)):
        _ = IPv4Address.parse(text)


def test_error_byte() raises:
    _bad("", 0)
    _bad(" 1.2.3.4", 0)
    _bad("+1.2.3.4", 0)
    _bad("01.2.3.4", 1)
    _bad("1.2.3.256", 8)
    _bad("1.2.3.1000", 9)
    _bad("1..3.4", 2)
    _bad("1.2", 3)
    _bad("1.2.3.", 6)
    _bad("1.2.3.4.", 7)
    _bad("1.2.3.4\0", 7)
    _bad("1.2.3.4:80", 7)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
