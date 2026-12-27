from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BuilderError, SequenceBuilder
from lifetime_probe import LifetimeProbe


def test_checked_before_first_call() raises:
    var i = 0

    def make() {mut i} -> Int:
        i += 1
        return i * 3

    var b = SequenceBuilder[Int](4)
    b.generate(0, make)
    with assert_raises(error=BuilderError.invalid_count):
        b.generate(-1, make)
    b.repeat(1, 7)
    with assert_raises(error=BuilderError.capacity_exceeded):
        b.generate(Int.max, make)
    b.generate(3, make)
    assert_equal(i, 3)
    var expected: List[Int] = [7, 3, 6, 9]
    assert_equal(b^.finish(), expected)


def _fill(count: ArcPointer[List[Int]]) raises:
    var i = ArcPointer[Int](0)
    var moves = ArcPointer[Int](0)

    def make() {i, count, moves} -> LifetimeProbe:
        i[] += 1
        return LifetimeProbe(i[] - 1, count, moves)

    var b = SequenceBuilder[LifetimeProbe](97)
    b.generate(11, make)
    b.generate(86, make)
    var data = b^.finish()
    assert_equal(i[], 97)
    for k in range(97):
        assert_equal(data[k].id, k)
        assert_equal(count[][k], 0)


def test_owned_results() raises:
    var count = ArcPointer(List[Int](length=97, fill=0))
    _fill(count)
    for n in count[]:
        assert_equal(n, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
