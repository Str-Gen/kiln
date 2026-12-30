"""Append word spans at each possible offset and check every bit."""

from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal
from datastructures import BitOrder, DynamicBitSet
from bit_growth_model import check_bits


def _append_model(
    mut model: List[Bool], src: ImmSpan[UInt64, _], order: BitOrder
):
    for word in src:
        for i in range(64):
            var j = i if order == BitOrder.lsb_first else 63 - i
            model.append(Bool((word >> UInt64(j)) & 1))


def test_block_seams() raises:
    var words: List[UInt64] = [97, 0, ~UInt64(0), 1, UInt64(1) << 63]
    var s = UInt64(20261230)
    for _ in range(260):
        s = s * 6364136223846793005 + 1442695040888963407
        words.append(s)
    var before = words.copy()
    for order in [BitOrder.lsb_first, BitOrder.msb_first]:
        comptime for p in range(7):
            comptime width = 1 << p
            for m in [
                0,
                1,
                width - 1,
                width,
                width + 1,
                2 * width,
                2 * width + 3,
            ]:
                for n in range(65):
                    var model = List[Bool](length=n, fill=True)
                    var bits = DynamicBitSet(n, True)
                    var src = ImmSpan(words)[1 : m + 1]
                    bits.append_blocks[width](src, order)
                    _append_model(model, src, order)
                    check_bits(bits, model)
    assert_equal(words, before)


def test_pop_and_mixed_orders() raises:
    var bits = DynamicBitSet()
    var model = List[Bool]()
    var words: List[UInt64] = [0, 0x80F7, 0xFFBB, ~UInt64(0)]
    for _ in range(65):
        bits.append_blocks(words)
        _append_model(model, words, BitOrder.lsb_first)
        assert_equal(bits.pop_back(), model.pop())
        bits.append_blocks[2](words, BitOrder.msb_first)
        _append_model(model, words, BitOrder.msb_first)
        check_bits(bits, model)
    var packed = bits.to_blocks(BitOrder.lsb_first)
    bits = DynamicBitSet.from_blocks(len(model), packed, BitOrder.lsb_first)
    check_bits(bits, model)


def test_shifted_group_remainders() raises:
    var words = List[UInt64](capacity=89)
    var s = UInt64(20261230)
    for _ in range(89):
        s = s * 6364136223846793005 + 1442695040888963407
        words.append(s)
    for order in [BitOrder.lsb_first, BitOrder.msb_first]:
        for origin in range(8):
            for m in range(1, 81):
                var src = ImmSpan(words)[origin : origin + m]
                var bits = DynamicBitSet(13, True)
                var model = List[Bool](length=13, fill=True)
                bits.append_blocks[8](src, order)
                _append_model(model, src, order)
                check_bits(bits, model)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
