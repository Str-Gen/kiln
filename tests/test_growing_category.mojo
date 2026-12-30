"""Owned first-seen category order and checked appends."""

from std.hash import Hasher
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import (
    GrowingCategoryAxis,
    GrowingHistogram,
    CategoryAxis,
    HistogramError as Failure,
)


def test_empty_and_capacity() raises:
    comptime A = GrowingCategoryAxis[String]
    var h = GrowingHistogram[A](A(), 0)
    assert_equal(h.limit(), 0)
    assert_equal(len(h), 0)
    assert_equal(h.index("a"), 0)
    with assert_raises(error=Failure.storage_bounds):
        _ = h.fill("a")
    var labels: List[String] = ["one", "one"]
    with assert_raises(error=Failure.invalid_axis):
        _ = A(labels)
    var a = A()
    assert_false(a.has_underflow())
    assert_false(a.has_overflow())
    var s = a.update("b")
    assert_equal(s.index, 0)
    assert_equal(s.shift, -1)
    assert_equal(a.update("b", 1).shift, 0)
    with assert_raises(error=Failure.storage_bounds):
        _ = a.update("b", 0)
    with assert_raises(error=Failure.storage_bounds):
        _ = a.update("a", 1)
    with assert_raises(error=Failure.invalid_index):
        _ = a.label(1)
    with assert_raises(error=Failure.invalid_index):
        _ = a.label(-1)
    assert_equal(a.label(0), String("b"))


def test_label_ownership_and_snapshots() raises:
    comptime A = GrowingCategoryAxis[String]
    var labels: List[String] = ["red", "blue"]
    var a = A(labels)
    var h = GrowingHistogram[A](a.copy(), 5)
    labels[0] = "pink"
    var label = String("a label long enough to own its own heap memory")
    var original = label.copy()
    var step = h.fill(label, 4)
    assert_equal(step.index, 2)
    assert_equal(step.shift, -1)
    label += " more"
    var saved = h.axis()
    var v = saved.label(2)
    v += "!"
    assert_equal(saved.label(2), original)
    assert_equal(saved.label(0), String("red"))
    _ = h.fill("red")
    _ = h.fill(original, 7)
    _ = h.fill("yellow", 0)
    assert_equal(h.at(0), UInt64(1))
    assert_equal(h.at(2), UInt64(11))
    assert_equal(len(a), 2)
    assert_equal(len(saved), 3)
    assert_equal(len(h), 4)
    var copy = h.copy()
    _ = copy.fill("new")
    _ = copy.fill(original)
    assert_equal(h.at(2), UInt64(11))
    assert_equal(copy.at(2), UInt64(12))
    assert_equal(len(h), 4)
    assert_equal(len(copy), 5)


@fieldwise_init
struct Key(Copyable, Equatable, Hashable, Movable):
    var rank: Int
    var description: String

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank

    def __hash__(self, mut h: Some[Hasher]):
        Int(7).__hash__(h)


def test_same_hash_and_first_representatives() raises:
    comptime A = GrowingCategoryAxis[Key]
    var h = GrowingHistogram[A](A(), 150)
    for i in range(150):
        _ = h.fill(Key(i, String("key ", i)))
    for i in range(150):
        var step = h.fill(Key(149 - i, "collision"))
        assert_equal(step.index, 149 - i)
        assert_equal(step.shift, 0)
    var saved = h.axis()
    for i in range(150):
        assert_equal(saved.label(i).description, String("key ", i))
        assert_equal(h.at(i), UInt64(2))
    with assert_raises(error=Failure.storage_bounds):
        _ = h.fill(Key(151, "too many"))
    assert_equal(len(h), 150)


def test_dictionary_order_against_list() raises:
    var labels = List[Int]()
    var counts = List[UInt64]()
    comptime A = GrowingCategoryAxis[Int]
    var h = GrowingHistogram[A](A(), 512)
    for i in range(2000):
        var x = ((i * i + 47 * i + 1) % 509) - 121
        var k = 0
        while k < len(labels) and labels[k] != x:
            k += 1
        var missing = k == len(labels)
        if missing:
            labels.append(x)
            counts.append(0)
        counts[k] += UInt64(i % 13)
        var s = h.fill(x, UInt64(i % 13))
        assert_equal(s.index, k)
        assert_equal(s.shift, -1 if missing else 0)
        assert_equal(h.at(k), counts[k])
        assert_equal(len(h), len(labels))
    var fixed = CategoryAxis[Int](labels)
    for x in range(-130, 400):
        assert_equal(h.index(x), fixed.index(x))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
