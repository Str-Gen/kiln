from std.collections import Set
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import SparseSet


def _audit(s: SparseSet, refset: Set[Int]) raises:
    assert_equal(len(s), len(refset))
    assert_equal(len(s.values()), len(s))
    for j in range(len(s)):
        var key = s.values()[j]
        assert_true(key in refset)
        assert_equal(s._sparse[key], j)
    for i in range(s.universe()):
        assert_equal(s.contains(i), i in refset)
        if i in refset:
            assert_equal(s.values()[s._sparse[i]], i)


def _step(mut s: SparseSet, mut refset: Set[Int], op: Int) raises:
    if op == 2 * s.universe():
        s.clear()
        refset.clear()
    elif op < s.universe():
        assert_equal(s.add(op), op not in refset)
        refset.add(op)
    else:
        var k = op - s.universe()
        assert_equal(s.remove(k), k in refset)
        refset.discard(k)
    _audit(s, refset)


def test_all_short_histories() raises:
    for code in range(16807):
        var s = SparseSet(3)
        var refset = Set[Int]()
        var x = code
        for _ in range(5):
            _step(s, refset, x % 7)
            x //= 7


def test_full_reverse_clear_and_stale_indices() raises:
    for n in [0, 1, 2, 63, 64, 65, 257]:
        var s = SparseSet(n)
        var refset = Set[Int]()
        for i in range(n):
            _step(s, refset, i)
        var old = s.copy()
        _step(s, refset, 2 * n)
        assert_equal(s._dense, old._dense)
        assert_equal(s._sparse, old._sparse)
        for i in range(n - 1, -1, -1):
            _step(s, refset, i)
        for i in range(0, n, 2):
            _step(s, refset, n + i)
        for i in range(n):
            assert_true(old.contains(i))


def test_seeded_mutations() raises:
    var seed = UInt64(9201)
    var s = SparseSet(97)
    var refset = Set[Int]()
    for _ in range(8192):
        seed = seed * 6364136223846793005 + 1442695040888963407
        _step(s, refset, Int((seed >> 32) % 195))


def test_invalid_domain_and_atomicity() raises:
    for n in [Int.min, -1, Int.max]:
        with assert_raises():
            _ = SparseSet(n)
    for n in [0, 16]:
        var s = SparseSet(n)
        if n:
            _ = s.add(3)
        for bad in [Int.min, -1, n, Int.max]:
            assert_false(s.contains(bad))
            with assert_raises():
                _ = s.add(bad)
            with assert_raises():
                _ = s.remove(bad)
            assert_equal(len(s), Int(n > 0))
            assert_equal(s.contains(3), n > 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
