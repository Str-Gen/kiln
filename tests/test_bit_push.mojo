"""Check every tail position and compare with fixed-size stdlib BitSet."""

from std.collections import BitSet
from std.testing import TestSuite, assert_equal
from datastructures import DynamicBitSet
from bit_growth_model import check_bits


def test_growing_prefix() raises:
    var bits = DynamicBitSet()
    var model = List[Bool]()
    var fixed = BitSet[1027]()
    var s = UInt64(20261230)
    for i in range(1027):
        s = s * 6364136223846793005 + 1442695040888963407
        var value = Bool(s >> 63)
        bits.push_back(value)
        model.append(value)
        if value:
            fixed.set(i)
        check_bits(bits, model)
        assert_equal(bits.count(), len(fixed))
        assert_equal(bits.test(i), fixed.test(i))
    for i in range(1027):
        assert_equal(bits.test(i), fixed.test(i))


def test_after_resize_and_flip() raises:
    for n in range(130):
        var bits = DynamicBitSet(193, True)
        bits.resize(n)
        var prior = bits.copy()
        bits.push_back(False)
        bits.push_back(True)
        bits.flip_all()
        bits.push_back(False)
        var model = List[Bool](length=n, fill=False)
        model.append(True)
        model.append(False)
        model.append(False)
        check_bits(bits, model)
        assert_equal(prior.count(), n)
        assert_equal(len(prior), n)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
