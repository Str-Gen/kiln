from std.collections import MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    IPv4Address,
    IPv6Address,
    IPv4Network,
    IPv6Network,
    IPAddressError,
)


def _check[v6: Bool](spelled: String) raises:
    def write(output: MutSpan[UInt8, _]) raises IPAddressError {spelled} -> Int:
        comptime if v6:
            return IPv6Network.parse(spelled).format_to(output)
        else:
            return IPv4Network.parse(spelled).format_to(output)

    var n = spelled.byte_length()
    var buf = List[UInt8](length=n + 4, fill=255)
    for k in range(n):
        with assert_raises(error=IPAddressError.output_full(n)):
            _ = write(MutSpan(buf)[1 : k + 1])
    for c in buf:
        assert_equal(c, 255)
    for k in [n, n + 2]:
        assert_equal(write(MutSpan(buf)[1 : k + 1]), n)
        for i in range(n):
            assert_equal(buf[1 + i], spelled.as_bytes()[i])
        assert_equal(buf[n + 1], 255)


def test_all_lengths() raises:
    for p in range(33):
        var a = IPv4Network(IPv4Address(UInt32.max), p)
        var spelled = String(a.network(), "/", p, sep="")
        assert_equal(String(a), spelled)
        assert_equal(IPv4Network.parse(spelled.as_bytes()), a)
        assert_equal(
            IPv4Network.parse(String("255.255.255.255/", p, sep="")), a
        )
        _check[False](spelled)
    for p in range(129):
        for text in [
            "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff",
            "::ffff:192.0.2.5",
        ]:
            var b = IPv6Network(IPv6Address.parse(text), p)
            var spelled = String(b.network(), "/", p, sep="")
            assert_equal(String(b), spelled)
            assert_equal(IPv6Network.parse(spelled.as_bytes()), b)
            assert_equal(IPv6Network.parse(String(text, "/", p, sep="")), b)
            _check[True](spelled)


def test_invalid() raises:
    for s in ["", "1.2.3.4", "1.2.3.4/"]:
        with assert_raises(error=IPAddressError.invalid(s.byte_length())):
            _ = IPv4Network.parse(s)
    for s in [
        "1.2.3.4/33",
        "1.2.3.4/00",
        "1.2.3.4/4/",
        "1.2.3.4/8 ",
        "1.2.3.4/9\0",
    ]:
        with assert_raises(error=IPAddressError.invalid(9)):
            _ = IPv4Network.parse(s)
    for s in ["::/+3", "::/-1", "::/x", ":://8"]:
        with assert_raises(error=IPAddressError.invalid(3)):
            _ = IPv6Network.parse(s)
    with assert_raises(error=IPAddressError.invalid(5)):
        _ = IPv6Network.parse("::/1299999999999999999")
    with assert_raises(error=IPAddressError.invalid(0)):
        _ = IPv6Network.parse("[::]/0")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
