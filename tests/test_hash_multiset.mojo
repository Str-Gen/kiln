from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import HashMultiSet
from std.collections import Counter


def constant(x: Int) -> UInt64:
    return 0


def test_counts() raises:
    var bag = HashMultiSet[Int, constant]()
    var counts = Counter[Int]()
    var expanded = List[Int]()
    var state = UInt64(31)
    for i in range(3000):
        state = state * 6364136223846793005 + 1442695040888963407
        var k = Int((state >> 16) % 101)
        if i < 256 or state % 5 < 3:
            bag.insert(k)
            counts[k] += 1
            expanded.append(k)
        else:
            var remove = counts[k] if state % 5 == 4 else min(1, counts[k])
            if state % 5 == 4:
                assert_equal(bag.erase_all(k), remove)
            else:
                assert_equal(bag.erase_one(k), remove != 0)
            counts[k] -= remove
            for j in range(len(expanded) - 1, -1, -1):
                if remove and expanded[j] == k:
                    _ = expanded.pop(j)
                    remove -= 1
        assert_equal(bag.count(k), counts[k])
        assert_equal(len(bag), len(expanded))
        if i % 31 == 0:
            sort(expanded)
            var cursor = 0
            var groups = 0
            for x in range(101):
                assert_equal(bag.count(x), counts[x])
                groups += Int(bag.count(x) > 0)
                for _ in range(bag.count(x)):
                    assert_equal(expanded[cursor], x)
                    cursor += 1
            assert_equal(cursor, len(expanded))
            assert_equal(groups, bag.distinct())
    assert_false(bag.erase_one(999))
    assert_equal(bag.erase_all(999), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
