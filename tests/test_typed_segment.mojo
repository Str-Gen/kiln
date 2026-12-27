from std.testing import TestSuite, assert_equal
from std.memory import ArcPointer
from datastructures import VariantCollection
from lifetime_probe import LifetimeProbe


def _sum(rows: VariantCollection[Int, Int]) -> Int:
    var v = rows.segment[0]()
    var total = 0
    for x in v:
        total += x
    return total


def test_origin_and_disjoint_types() raises:
    var rows = VariantCollection[Int, Int]()
    assert_equal(len(rows.segment[0]()), 0)
    for i in range(17):
        rows.append[0](i)
        rows.append[1](-i)
    var s = rows.segment[0]()[2:11]
    for ref v in s:
        v += 10
    assert_equal(_sum(rows), 136 + 90)
    for i in range(17):
        assert_equal(rows.segment[1]()[i], -i)
    rows.append[0](1)
    assert_equal(_sum(rows), 227)


def test_noncopyable_borrow() raises:
    var count = ArcPointer(List[Int](length=12, fill=0))
    var moves = ArcPointer[Int](0)
    var rows = VariantCollection[Int, LifetimeProbe]()
    for i in range(12):
        rows.append[1](LifetimeProbe(i, count, moves))
    var previous = moves[]
    var s = rows.segment[1]()
    for i in range(len(s)):
        assert_equal(s[i].id, i)
    assert_equal(moves[], previous)
    rows.clear()
    for n in count[]:
        assert_equal(n, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
