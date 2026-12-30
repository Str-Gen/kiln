"""Check 129 prefix lengths without native 128-bit arithmetic in the oracle."""
from std.net import Ipv6Addr
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import IPv6Address, IPv6Network, IPPrefixError


def test_all_bits() raises:
    for s in [
        "::",
        "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff",
        "2001:db8:a:55aa:1::9",
        "::ffff:192.0.2.1",
    ]:
        var a = IPv6Address.parse(s)
        var bits = a.octets()
        var mask = SIMD[DType.uint8, 16](0)
        var octets = Ipv6Addr.unspecified.octets()
        for p in range(129):
            var net = IPv6Network(a, p)
            assert_equal(net.prefix_length(), p)
            assert_equal(net.netmask().octets(), mask)
            for i in range(16):
                octets[i] = mask[i] & bits[i]
            var model = Ipv6Addr(octets=octets.copy()).octets()
            for i in range(16):
                assert_equal(net.network().octets()[i], model[i])
                assert_equal(net.last_address().octets()[i], bits[i] | ~mask[i])
            assert_true(net == IPv6Network(net.last_address(), p))
            assert_true(net.contains(a))
            assert_false(net.is_subnet_of(net))
            for i in range(128):
                var changed = bits
                changed[i // 8] ^= UInt8(128) >> UInt8(i % 8)
                assert_equal(net.contains(IPv6Address(changed)), i >= p)
            if p < 128:
                assert_true(IPv6Network(a, p + 1).is_subnet_of(net))
                mask[p // 8] |= UInt8(128) >> UInt8(p % 8)


def test_invalid() raises:
    for p in [Int.min, -1, 129, Int.max]:
        with assert_raises(error=IPPrefixError.invalid_length(p)):
            _ = IPv6Network(IPv6Address(SIMD[DType.uint8, 16](0)), p)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
