from std.collections import Span
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import IPv4Address, IPAddressError


def test_every_capacity() raises:
    for s in [
        String("0.0.0.0"),
        String("255.255.255.255"),
        String("1.10.100.99"),
    ]:
        var a = IPv4Address.parse(s)
        var n = s.byte_length()
        for k in range(18):
            var data = List[UInt8](length=19, fill=87)
            if k < n:
                with assert_raises(error=IPAddressError.output_full(n)):
                    _ = a.format_to(Span(data)[1 : k + 1])
                for c in data:
                    assert_equal(c, UInt8(87))
            else:
                assert_equal(a.format_to(Span(data)[1 : k + 1]), n)
                assert_equal(String(from_utf8=data[1 : n + 1]), s)
                assert_equal(data[n + 1], 87)
                assert_equal(data[0], 87)


def test_repeated_values() raises:
    var v = UInt32(20261227)
    for _ in range(8192):
        v = v * 1664525 + 1013904223
        assert_equal(IPv4Address.parse(String(IPv4Address(v))).value, v)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
