from std.testing import TestSuite, assert_equal
from std.memory import ArcPointer
from datastructures import VariantCollection
from lifetime_probe import LifetimeProbe


def test_arbitrary_arity_and_growing() raises:
    var rows = VariantCollection[Int, String, Float64, List[Int], Int]()
    assert_equal(len(rows), 0)
    for i in range(129):
        rows.append[0](i)
        if i % 2 == 0:
            rows.append[1](String(i))
        if i % 3 == 0:
            rows.append[2](Float64(i))
        if i % 5 == 0:
            rows.append[3]([i, 2 * i])
        if i % 7 == 0:
            rows.append[4](-i)
        assert_equal(rows.count[0](), i + 1)
        assert_equal(rows.count[1](), i // 2 + 1)
        assert_equal(rows.count[2](), i // 3 + 1)
        assert_equal(rows.count[3](), i // 5 + 1)
        assert_equal(rows.count[4](), i // 7 + 1)
        assert_equal(len(rows), i + i // 2 + i // 3 + i // 5 + i // 7 + 5)
    var moved = rows^
    for i in range(moved.count[4]()):
        assert_equal(moved.segment[4]()[i], -7 * i)
    moved.clear()
    assert_equal(len(moved), 0)
    moved.append[3]([77])
    assert_equal(moved.segment[3]()[0][0], 77)


def test_one_type() raises:
    var data = VariantCollection[Int]()
    data.append[0](42)
    assert_equal(data.segment[0]()[0], 42)


def test_destruction() raises:
    var count = ArcPointer(List[Int](length=97, fill=0))
    var moves = ArcPointer[Int](0)
    var rows = VariantCollection[LifetimeProbe, Int, LifetimeProbe]()
    for i in range(97):
        if i % 2 == 0:
            rows.append[0](LifetimeProbe(i, count, moves))
        else:
            rows.append[2](LifetimeProbe(i, count, moves))
        rows.append[1](i)
    for v in count[]:
        assert_equal(v, 0)
    rows.clear()
    for v in count[]:
        assert_equal(v, 1)
    assert_equal(len(rows), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()


def test_conditional_copy() raises:
    var rows = VariantCollection[String, List[Int]]()
    rows.append[0]("a")
    rows.append[1]([4, 7])
    var other = rows.copy()
    var xs = other.segment[1]()
    xs[0].append(13)
    assert_equal(len(rows.segment[1]()[0]), 2)
    assert_equal(len(other.segment[1]()[0]), 3)
    rows.clear()
    assert_equal(other.segment[0]()[0], "a")
