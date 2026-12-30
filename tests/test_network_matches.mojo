"""Check independent high-bit witnesses and truncated ordered writes."""
from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal
from datastructures import IPv4Address, IPv6Address, IPv4Network, IPv6Network


def _check[w: Int](p: Int, n: Int, cap: Int) raises:
    var a = IPv4Address(0xC00002FF)
    var b = IPv6Address.from_ipv4(a)
    var v4 = IPv4Network(a, p % 33)
    var v6 = IPv6Network(b, p)
    var first: List[IPv4Address] = [a]
    var second: List[IPv6Address] = [b]
    var hits4 = 0
    var hits6 = 0
    for i in range(n):
        var bit = (i * 41 + p) % 128
        first.append(
            IPv4Address(a.value ^ (UInt32(1) << UInt32(31 - bit % 32)))
        )
        var x = b.octets()
        x[bit // 8] ^= UInt8(128) >> UInt8(bit % 8)
        second.append(IPv6Address(x))
        hits4 += Int(bit % 32 >= p % 33)
        hits6 += Int(bit >= p)
    var left = ImmSpan(first)[1:]
    var right = ImmSpan(second)[1:]
    assert_equal(v4.count_matches[w](left), hits4)
    assert_equal(v6.count_matches[w](right), hits6)
    assert_equal(v4.count_matches(left), hits4)
    assert_equal(v6.count_matches(right), hits6)
    var buf = List[UInt8](length=cap + 2, fill=7)
    var other = buf.copy()
    var stop = min(n, cap)
    assert_equal(v4.matches_into[w](left, MutSpan(buf)[1 : 1 + cap]), stop)
    assert_equal(v6.matches_into[w](right, MutSpan(other)[1 : 1 + cap]), stop)
    assert_equal(buf[0], 7)
    assert_equal(other[0], 7)
    for i in range(cap + 1):
        var bit = (i * 41 + p) % 128
        assert_equal(
            Int(buf[1 + i]), Int(bit % 32 >= p % 33) if i < stop else 7
        )
        assert_equal(Int(other[1 + i]), Int(bit >= p) if i < stop else 7)


def test_batches() raises:
    comptime for w in [1, 2, 4, 8, 16]:
        for p in range(129):
            _check[w](p, 35, p % 39)
        for n in range(35):
            _check[w](67, n, 38)
            _check[w](64, n, 0)


def test_duplicates() raises:
    var p = IPv6Network.parse("2001:db8::1/128")
    var many = List[IPv6Address](length=65539, fill=p.network())
    assert_equal(p.count_matches[16](ImmSpan(many)), len(many))


def test_both_halves() raises:
    for p in range(129):
        var x = SIMD[DType.uint8, 16](0)
        for j in range(16):
            x[j] = UInt8(197 * j + p * 17)
        var a = IPv6Address(x)
        var prefix = IPv6Network(a, p)
        var data = List[IPv6Address](capacity=131)
        data.append(prefix.last_address())
        for i in range(128):
            var y = x
            y[i // 8] ^= UInt8(128) >> UInt8(i % 8)
            data.append(IPv6Address(y))
        data.append(a)
        var flags = List[UInt8](length=len(data), fill=2)
        comptime for w in [1, 2, 4, 8, 16]:
            assert_equal(prefix.count_matches[w](ImmSpan(data)), 130 - p)
            _ = prefix.matches_into[w](ImmSpan(data), MutSpan(flags))
            for i in range(len(data)):
                assert_equal(Int(flags[i]), Int(i == 0 or i > p))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
