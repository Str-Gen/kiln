from std.collections import Span
from std.testing import TestSuite, assert_equal
from datastructures import random_bits, SplitMix64


def test_pinned_seed_and_wrap() raises:
    var stream = SplitMix64()
    assert_equal(stream.next_word(), UInt64(15963217749786287401))
    assert_equal(stream.next_word(), UInt64(9670965391303607583))
    var initial = SplitMix64(0xA164B43C8F634A13)
    initial.discard(2)
    assert_equal(initial.next_word(), stream.next_word())
    var s = SplitMix64(1)
    var saved = s.copy()
    s.discard(UInt64.max)
    _ = s.next_word()
    assert_equal(s.next_word(), UInt64(10451216379200822465))
    assert_equal(random_bits[64](saved), UInt64(10451216379200822465))
    var high = SplitMix64(UInt64.max)
    assert_equal(high.next_word(), UInt64(16490336266968443936))


def test_consecutive_fills() raises:
    comptime for w in [1, 2, 4, 8]:
        var a = SplitMix64(20261227)
        var b = a.copy()
        for n in range(132):
            var words = List[UInt64](length=n + 2, fill=19)
            a.fill[w](Span(words)[1 : n + 1])
            assert_equal(words[0], 19)
            assert_equal(words[n + 1], 19)
            for i in range(n):
                assert_equal(words[i + 1], b.next_word())
            a.discard(UInt64(n))
            for _ in range(n):
                _ = b.next_word()
            assert_equal(a.next_word(), b.next_word())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
