from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import IPv4Address, IPv6Address, IPAddressError, URIView


def test_accepted() raises:
    for x in [
        String("::"),
        String("::1"),
        String("1::"),
        String("2001:DB8::8:800:200C:417A"),
        String("1:2:3:4:5:6:7:8"),
        String("::ffff:192.0.2.1"),
        String("0:0:0:0:0:0:192.0.2.1"),
        String("1:2:3:4:5:6:7::"),
    ]:
        var a = IPv6Address.parse(x)
        assert_equal(IPv6Address.parse(String(a)), a)
        var uri = String("u://[", x, "]/", sep="")
        _ = URIView(uri.as_bytes())
    var a = IPv6Address.parse("2001:DB8::1")
    var octets = a.octets()
    assert_equal(octets[0], 32)
    assert_equal(octets[1], 1)
    assert_equal(octets[2], 13)
    assert_equal(octets[3], 184)
    assert_equal(octets[15], 1)
    assert_true(not a.is_v4_mapped())
    var mapped = IPv6Address.from_ipv4(IPv4Address(0xC0000201))
    assert_true(mapped.is_v4_mapped())
    assert_equal(mapped, IPv6Address.parse("::ffff:c000:201"))


def test_rejected() raises:
    for x in [
        String(""),
        String(":"),
        String(":::1"),
        String("1::2::3"),
        String("1:2:3"),
        String("1:2:3:4:5:6:7:8:9"),
        String("1:2:3:4:5:6:7:8::"),
        String("1:2:3:4:5:6:7:"),
        String("::xyz"),
        String("12345::"),
        String("::1%25zone"),
        String("::192.00.2.1"),
        String("::256.0.0.0"),
        String("::192.0.2.1:2"),
        String("1:2:3:4:5:6:7:192.0.2.1"),
        String("::1\0"),
        String("[::1]"),
    ]:
        with assert_raises():
            _ = IPv6Address.parse(x)
        var uri = String("u://[", x, "]/", sep="")
        with assert_raises():
            _ = URIView(uri.as_bytes())
    with assert_raises(error=IPAddressError.invalid(4)):
        _ = IPv6Address.parse("1::2::3")
    with assert_raises(error=IPAddressError.invalid(9)):
        _ = IPv6Address.parse("::ffff:256.0.0.0")
    with assert_raises(error=IPAddressError.invalid(4)):
        _ = IPv6Address.parse("12345::")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
