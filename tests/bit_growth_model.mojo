"""Check packed growth against a Boolean list, including every padding bit."""

from std.testing import assert_equal
from datastructures import BitOrder, DynamicBitSet


def check_bits(bits: DynamicBitSet, model: List[Bool]) raises:
    assert_equal(len(bits), len(model))
    var words = bits.to_blocks(BitOrder.lsb_first)
    assert_equal(len(words), (len(model) + 63) // 64)
    var count = 0
    for i in range(len(model)):
        if bits.test(i) != model[i]:
            raise Error("membership differs at ", i)
        count += Int(model[i])
    assert_equal(bits.count(), count)
    if len(model) % 64:
        assert_equal(
            words[len(words) - 1] >> UInt64(len(model) % 64), UInt64(0)
        )
