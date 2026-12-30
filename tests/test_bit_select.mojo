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


def _check_large(var bits: DynamicBitSet, step: Int) raises:
    # The positions come from the bitset iterator, not the directory.
    var ones = bits.set_bits()
    var clear = (~bits).set_bits()
    var n = len(bits)
    var index = BitRank(bits^)
    for value in [False, True]:
        ref positions = ones if value else clear
        assert_equal(index.count(value), len(positions))
        for k in range(0, len(positions), 1 if value else step):
            if index.select(k, value) != positions[k]:
                assert_equal(index.select(k, value), positions[k])
        for back in range(1, min(len(positions), 5000) + 1):
            var k = len(positions) - back
            if index.select(k, value) != positions[k]:
                assert_equal(index.select(k, value), positions[k])
        assert_equal(index.select(len(positions), value), n)


def _flipped(bits: DynamicBitSet) -> DynamicBitSet:
    return ~bits


def test_subgroup_cutoff() raises:
    # Put 256 matches at each stride so the next subgroup starts just
    # below, at and above 128 blocks away, in mixed long/short order.
    for gap in [126, 127, 128, 129, 400]:
        for shift in [0, 1, 511]:
            var positions = List[Int]()
            var at = shift
            for j in range(40):
                for i in range(256):
                    positions.append(at + i)
                at += (gap if j % 3 else 1) * 512
            var bits = DynamicBitSet(at + 77)
            for p in positions:
                bits.set(p)
            _check_large(_flipped(bits), 1 << 20)
            _check_large(bits^, 997)


def test_spread_subgroups() raises:
    # Uniform strides around 256 matches per 128 blocks, plus partial
    # final groups on both sides of the group size.
    for stride in [1, 2, 255, 256, 257, 700, 4095]:
        for count in [255, 256, 257, 4095, 4096, 4097, 8200]:
            var bits = DynamicBitSet(stride * count + 3)
            for i in range(count):
                bits.set(i * stride)
            _check_large(bits^, 4999)


def test_wide_groups() raises:
    # Straddle the 2^15-block span that selects explicit positions.
    comptime WIDE = (1 << 15) * 512
    for blocks in [(1 << 15) - 1, 1 << 15, (1 << 15) + 1]:
        for count in [2, 256, 4096]:
            var bits = DynamicBitSet(2 * WIDE + 4000)
            for i in range(count - 1):
                bits.set(i * 3)
            bits.set(blocks * 512)
            for i in range(4500):
                bits.set(blocks * 512 + 700 + i)
            _check_large(bits^, 100003)
    # One group with every match far apart, then a dense one.
    var bits = DynamicBitSet(4096 * 5000 + 9000)
    for i in range(4096):
        bits.set(i * 5000 + i % 7)
    for i in range(5000):
        bits.set(4096 * 5000 + i)
    _check_large(_flipped(bits), 100003)
    _check_large(bits^, 100003)


def test_copy_and_rank_only() raises:
    var bits = DynamicBitSet(600_000)
    for i in range(5000):
        bits.set(i * 113)
    var slim = BitRank[selectable=False](bits.copy())
    var index = BitRank(bits^)
    var copy = index.copy()
    index = BitRank(DynamicBitSet())
    assert_equal(index.select(0), 0)
    for k in range(5000):
        assert_equal(copy.select(k), k * 113)
        assert_equal(slim.rank(k * 113), k)
    assert_equal(len(slim._ones._groups), 0)
    assert_equal(len(slim._zeros._groups), 0)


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
