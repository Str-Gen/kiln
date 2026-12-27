from std.collections import Span
from std.testing import TestSuite, assert_equal
from datastructures import BigInt


def test_orders_padding_and_ownership() raises:
    var bytes: List[UInt8] = [97, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 65]
    var a = BigInt.from_magnitude(Span(bytes)[1:12], negative=True)
    var b = BigInt.from_magnitude(Span(bytes)[1:12], big_endian=False)
    bytes[3] = 0
    assert_equal(a.to_string(16), "-10203040506070809")
    assert_equal(b.to_string(16), "908070605040302010000")
    var little: List[UInt8] = [9, 8, 7, 6, 5, 4, 3, 2, 1]
    var copy = a.magnitude_bytes(big_endian=False)
    assert_equal(copy, little)
    copy[0] = 0
    assert_equal(a.magnitude_bytes(big_endian=False), little)


def test_zero_and_empty() raises:
    var data = List[UInt8](length=70, fill=0)
    for n in range(71):
        var x = BigInt.from_magnitude(Span(data)[:n], negative=True)
        assert_equal(x.sign(), 0)
        assert_equal(x.magnitude_bytes(), [UInt8(0)])


def test_byte_polynomial() raises:
    var bytes = List[UInt8]()
    var value = BigInt()
    for i in range(1, 514):
        var d = UInt8(53 * i)
        value = value * BigInt(256) + BigInt(Int(d))
        bytes.append(d)
        assert_equal(BigInt.from_magnitude(Span(bytes)), value)
        assert_equal(value.magnitude_bytes(), bytes)
        var reverse = value.magnitude_bytes(big_endian=False)
        for j in range(i):
            assert_equal(reverse[i - 1 - j], bytes[j])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
