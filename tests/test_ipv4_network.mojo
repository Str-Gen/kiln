"""Compute inclusive endpoints one bit at a time."""
from std.net import Ipv4Addr
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import IPv4Address, IPv4Network, IPPrefixError


def test_lengths() raises:
    for x in [UInt32(0), UInt32.max, UInt32(0xC0000223), UInt32(0x5555AAAA)]:
        var a = IPv4Address(x)
        var mask: UInt32 = 0
        for p in range(33):
            var net = IPv4Network(a, p)
            var lo = Ipv4Addr(bits=x & mask)
            var hi = Ipv4Addr(bits=x | ~mask)
            assert_equal(net.prefix_length(), p)
            assert_equal(net.netmask().value, mask)
            assert_equal(String(net.network()), String(lo))
            assert_equal(net.last_address().value, hi.bits())
            assert_true(net == IPv4Network(IPv4Address(lo.bits()), p))
            assert_true(net.contains(a))
            assert_true(net.contains(net.network()))
            assert_true(net.contains(net.last_address()))
            for i in range(32):
                assert_equal(
                    net.contains(
                        IPv4Address(x ^ (UInt32(1) << UInt32(31 - i)))
                    ),
                    i >= p,
                )
            for q in range(33):
                assert_equal(net.is_subnet_of(IPv4Network(a, q)), q < p)
                assert_false(
                    net.is_subnet_of(IPv4Network(IPv4Address(~x), max(1, q)))
                )
            mask = (mask >> 1) | 0x80000000


def test_reject() raises:
    for p in [Int.min, -1, 33, Int.max]:
        with assert_raises(error=IPPrefixError.invalid_length(p)):
            _ = IPv4Network(IPv4Address(0), p)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
