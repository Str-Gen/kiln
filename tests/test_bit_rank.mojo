from std.collections import BitSet
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import DynamicBitSet, BitRank


def _check(n: Int, pattern: Int) raises:
    var bits = DynamicBitSet(n)
    var refbits = BitSet[4097]()
    var model = List[Bool](capacity=n)
    var s = UInt64(1301 + n)
    for i in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        var yes = (
            pattern == 1
            or (pattern == 2 and i % 64 == 63)
            or (pattern == 3 and i % 512 == 0)
            or (pattern == 4 and (s >> 63) == 1)
        )
        if yes:
            bits.set(i)
            refbits.set(i)
        model.append(yes)
    var index = BitRank(bits^)
    assert_equal(len(index), n)
    assert_equal(index.count(), len(refbits))
    assert_equal(index.count(False), n - len(refbits))
    assert_equal(len(index._samples), (n + 511) // 512 + 1)
    var ones = 0
    for i in range(n + 1):
        assert_equal(index.rank(i), ones)
        assert_equal(index.rank(i, False), i - ones)
        if i % 512 == 0:
            assert_equal(index._samples[i // 512], ones)
        if i < n:
            assert_equal(index.test(i), model[i])
            assert_equal(index.test(i), refbits.test(i))
            ones += Int(model[i])


def test_all_prefixes() raises:
    for pattern in range(5):
        for n in range(138):
            _check(n, pattern)
        for base in [512, 1024, 1536, 2048]:
            for n in range(base - 9, base + 10):
                _check(n, pattern)
        for n in [4095, 4096, 4097]:
            _check(n, pattern)


def test_errors_and_ownership() raises:
    var flags = DynamicBitSet(513, True)
    var index = BitRank(flags.copy())
    var snapshot = index.copy()
    flags.flip_all()
    flags.resize(0)
    index = BitRank(flags^)
    assert_equal(index.rank(0), 0)
    assert_equal(index.rank(0, False), 0)
    assert_equal(snapshot.rank(513), 513)
    for i in [Int.min, -1, 514, Int.max]:
        with assert_raises():
            _ = snapshot.rank(i)
    for i in [-1, 513, Int.max]:
        with assert_raises():
            _ = snapshot.test(i)
    with assert_raises():
        _ = index.rank(1)
    with assert_raises():
        _ = index.test(0)
    assert_equal(snapshot.rank(511), 511)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
