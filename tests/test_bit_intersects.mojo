"""Compare across unequal lengths, word boundaries and SIMD tails."""

from std.collections import BitSet
from std.testing import TestSuite, assert_equal
from datastructures import DynamicBitSet


def _check(a: DynamicBitSet, b: DynamicBitSet, expected: Bool) raises:
    assert_equal(a.intersects(b), expected)
    comptime for p in range(7):
        assert_equal(a.intersects[1 << p](b), expected)
        assert_equal(b.intersects[1 << p](a), expected)


def test_different_sizes() raises:
    for m in range(130):
        var a = DynamicBitSet(m)
        for i in range(1, m, 3):
            a.set(i)
        _check(a, a, m > 1)
        for n in range(130):
            var b = DynamicBitSet(n)
            for i in range(n):
                b.set(i, i >= m or i % 3 != 1)
            _check(a, b, False)
            if n:
                b.set(n - 1)
                _check(a, b, n <= m and n % 3 == 2)


def test_all_lanes() raises:
    var a = DynamicBitSet(64 * 133 + 11, True)
    var b = DynamicBitSet(len(a) + 52)
    b.set(len(a))
    for i in range(len(a)):
        _check(a, b, False)
        b.set(i)
        _check(a, b, True)
        b.reset(i)
    for k in range(132):
        var n = k * 64 + 1
        var short = DynamicBitSet(n, True)
        b.set(n - 1)
        _check(short, b, True)
        b.reset(n - 1)
        _check(short, b, False)
    assert_equal(a.count(), len(a))
    assert_equal(b.set_bits(), [len(a)])


def test_fixed_reference() raises:
    var state = UInt64(20261230)
    for trial in range(257):
        var a = DynamicBitSet(1027)
        var b = DynamicBitSet(1027)
        var x = BitSet[1027]()
        var y = BitSet[1027]()
        for i in range(1027):
            state = state * 6364136223846793005 + 1442695040888963407
            if (state >> 60) == 0:
                a.set(i)
                x.set(i)
            if Int(state >> 55) % 17 == trial % 17:
                b.set(i)
                y.set(i)
        var both = x.intersection(y)
        _check(a, b, Bool(both))
        assert_equal(a.intersection_count(b), len(both))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
