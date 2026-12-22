from std.collections import BitSet
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BitRank, DynamicBitSet


def _check(bits: DynamicBitSet, model: List[Bool]) raises:
    var index = BitRank(bits.copy())
    for value in [False, True]:
        var positions = List[Int]()
        for i in range(len(model)):
            if model[i] == value:
                positions.append(i)
        assert_equal(len(positions), index.count(value))
        if value:
            assert_equal(positions, bits.set_bits())
        else:
            assert_equal(positions, (~bits).set_bits())
        for k in range(len(positions)):
            var found = index.select(k, value)
            assert_equal(found, positions[k])
            assert_equal(index.test(found), value)
            assert_equal(index.rank(found, value), k)
            assert_equal(index.rank(found + 1, value), k + 1)
        assert_equal(index.select(len(positions), value), len(model))
        assert_equal(index.select(Int.max, value), len(model))


def test_exhaustive_masks() raises:
    for n in range(12):
        for mask in range(1 << n):
            var bits = DynamicBitSet(n)
            var model = List[Bool](capacity=n)
            for i in range(n):
                var yes = (mask & (1 << i)) != 0
                bits.set(i, yes)
                model.append(yes)
            _check(bits, model)


def test_plateaus_and_padding() raises:
    for n in [
        1,
        63,
        64,
        65,
        127,
        128,
        511,
        512,
        513,
        1023,
        1024,
        1025,
        4095,
        4096,
        4097,
        8201,
    ]:
        for p in range(6):
            var bits = DynamicBitSet(n)
            var fixed = BitSet[8201]()
            var model = List[Bool](capacity=n)
            var s = UInt64(1401 + n)
            for i in range(n):
                s = s * 6364136223846793005 + 1442695040888963407
                var yes = (
                    p == 1
                    or (p == 2 and i == n - 1)
                    or (p == 3 and i < n - 1)
                    or (p == 4 and (i // 512) % 5 == 2)
                    or (p == 5 and (s >> 63) == 1)
                )
                if yes:
                    bits.set(i)
                    fixed.set(i)
                model.append(fixed.test(i))
            _check(bits, model)


def test_invalid_and_empty() raises:
    var index = BitRank(DynamicBitSet())
    assert_equal(index.select(0), 0)
    with assert_raises():
        _ = index.select(-1, False)
    index = BitRank(DynamicBitSet(1, True))
    with assert_raises():
        _ = index.select(Int.min)
    assert_equal(index.select(0), 0)
    assert_equal(index.select(0, False), 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
