from std.collections import Set
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import BloomFilter


def test_rates() raises:
    for m in [1, 63, 64, 65, 4099]:
        var b = BloomFilter(m, 5, 7)
        var same = BloomFilter(m, 5, 7)
        var exact = Set[UInt64]()
        for i in range(300):
            var x = UInt64(2 * i)
            exact.add(x)
            b.insert(x)
            var count = b.occupied()
            b.insert(x)
            same.insert(x)
            assert_equal(count, b.occupied())
            assert_equal(count, b._bits.count())
        var fp = 0
        for j in range(10000):
            var x = UInt64(j)
            assert_equal(b.may_contain(x), same.may_contain(x))
            if x in exact:
                assert_true(b.may_contain(x))
            elif b.may_contain(x):
                fp += 1
        if m == 1:
            assert_equal(fp, 9700)
        if m == 4099:
            assert_true(fp < 500)
        b.clear()
        assert_equal(b.occupied(), 0)
        assert_false(b.may_contain(0))
    with assert_raises():
        _ = BloomFilter(-1, 1, 1)
    with assert_raises():
        _ = BloomFilter(0, 1, 1)
    with assert_raises():
        _ = BloomFilter(1, 0, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
