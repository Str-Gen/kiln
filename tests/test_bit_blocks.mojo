from std.bit import bit_reverse
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BitOrder, DynamicBitSet


def test_known_words() raises:
    var low: List[UInt64] = [0x8000000000000089, 0x12]
    var high: List[UInt64] = [0x9100000000000001, 0x4800000000000000]
    var b = DynamicBitSet.from_blocks(69, low, BitOrder.lsb_first)
    var c = DynamicBitSet.from_blocks(69, high, BitOrder.msb_first)
    assert_equal(b.set_bits(), [0, 3, 7, 63, 65, 68])
    assert_equal(b.set_bits(), c.set_bits())
    assert_equal(b.to_blocks(BitOrder.msb_first), high)
    assert_equal(c.to_blocks(BitOrder.lsb_first), low)
    var copy = b.to_blocks(BitOrder.lsb_first)
    copy[0] = 0
    low[1] = 0
    high[0] = 0
    assert_equal(b.set_bits(), [0, 3, 7, 63, 65, 68])
    assert_equal(c.set_bits(), b.set_bits())
    c.assign_blocks(0, [], BitOrder.msb_first)
    assert_equal(len(c), 0)
    assert_equal(len(c.to_blocks(BitOrder.lsb_first)), 0)


def test_every_tail() raises:
    var s = UInt64(1601)
    for n in range(321):
        var model = DynamicBitSet(n)
        var k = (n + 63) // 64
        var low = List[UInt64](length=k, fill=0)
        var high = List[UInt64](length=k, fill=0)
        for i in range(n):
            s = s * 6364136223846793005 + 1442695040888963407
            if (s >> 63) == 1:
                model.set(i)
                low[i // 64] |= UInt64(1) << UInt64(i % 64)
                high[i // 64] |= UInt64(1) << UInt64(63 - i % 64)
        for j in range(k):
            assert_equal(high[j], bit_reverse(low[j]))
        assert_equal(model.to_blocks(BitOrder.lsb_first), low)
        assert_equal(model.to_blocks(BitOrder.msb_first), high)
        var actual = DynamicBitSet.from_blocks(n, high, BitOrder.msb_first)
        assert_equal(actual.set_bits(), model.set_bits())
        actual.assign_blocks(n, low, BitOrder.lsb_first)
        assert_equal(actual.set_bits(), model.set_bits())
        if n % 64:
            for i in range(n % 64, 64):
                var bad = low.copy()
                bad[k - 1] |= UInt64(1) << UInt64(i)
                with assert_raises():
                    actual.assign_blocks(n, bad, BitOrder.lsb_first)
                bad = high.copy()
                bad[k - 1] |= UInt64(1) << UInt64(63 - i)
                with assert_raises():
                    actual.assign_blocks(n, bad, BitOrder.msb_first)
                assert_equal(actual.to_blocks(BitOrder.lsb_first), low)


def test_reject_sizes_and_avoid_retaining_spare_space() raises:
    var b = DynamicBitSet(67, True)
    var input = List[UInt64](capacity=4096)
    input.append(UInt64(0))
    for order in [BitOrder.lsb_first, BitOrder.msb_first]:
        for n in [Int.min, -1, 0, 65, Int.max]:
            with assert_raises():
                b.assign_blocks(n, input, order)
            assert_equal(len(b), 67)
            assert_equal(b.count(), 67)
        with assert_raises():
            _ = DynamicBitSet.from_blocks(64, [], order)
        with assert_raises():
            _ = DynamicBitSet.from_blocks(63, [UInt64(0), 0], order)
    b.assign_blocks(1, input, BitOrder.lsb_first)
    assert_equal(b._words.capacity(), 1)
    assert_equal(b.count(), 0)
    assert_equal(input.capacity(), 4096)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
