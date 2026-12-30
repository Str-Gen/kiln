"""Check shrinking, alternating edits, and stale padding after regrowth."""

from std.collections import BitSet
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import DynamicBitSet
from bit_growth_model import check_bits


def test_empty() raises:
    var b = DynamicBitSet()
    with assert_raises(contains="empty"):
        _ = b.pop_back()
    check_bits(b, List[Bool]())
    b.push_back(True)
    assert_equal(b.pop_back(), True)
    with assert_raises(contains="empty"):
        _ = b.pop_back()
    b.push_back(False)
    assert_equal(b.pop_back(), False)


def test_drain_and_restore() raises:
    var fixed = BitSet[513]()
    var bits = DynamicBitSet(513, True)
    var model = List[Bool](length=513, fill=True)
    fixed.set_all()
    for i in range(512, -1, -1):
        assert_equal(bits.pop_back(), model.pop())
        fixed.clear(i)
        assert_equal(bits.count(), len(fixed))
        check_bits(bits, model)
        bits.push_back(False)
        assert_equal(bits.test(i), fixed.test(i))
        assert_equal(bits.pop_back(), False)
    bits.resize(513)
    assert_equal(bits.count(), 0)


def test_mixed() raises:
    var b = DynamicBitSet()
    var model = List[Bool]()
    var s = UInt64(20261230)
    for i in range(2049):
        s = s * 6364136223846793005 + 1442695040888963407
        if not model or (s >> 60) < 9:
            var bit = Bool((s >> 32) & 1)
            model.append(bit)
            b.push_back(bit)
        else:
            assert_equal(b.pop_back(), model.pop())
        if i % 23 == 0:
            b.flip_all()
            for j in range(len(model)):
                model[j] = not model[j]
        check_bits(b, model)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
