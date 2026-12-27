from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import generated, IntSum, inclusive_scan, ViewError
from lifetime_probe import LifetimeProbe


def test_exact_pulls_and_exhaustion() raises:
    var calls = 0

    def make() {mut calls} -> Int:
        calls += 1
        return calls * calls

    var a = generated(5, make)
    assert_equal(a.bounds()[0], 5)
    assert_equal(calls, 0)
    assert_equal(next(a), 1)
    assert_equal(a.bounds()[1].value(), 4)
    var expected: List[Int] = [4, 13, 29, 54]
    assert_equal(inclusive_scan[IntSum](a), expected)
    for _ in range(3):
        with assert_raises():
            _ = next(a)
    assert_equal(calls, 5)


def test_empty_long_and_invalid() raises:
    var counter = ArcPointer[Int](0)

    def f() {counter} -> Int:
        counter[] += 1
        return counter[]

    for i in [Int.min, -1]:
        with assert_raises(error=ViewError.invalid_start):
            _ = generated(i, f)
    for _ in generated(0, f):
        counter[] += 10
    assert_equal(counter[], 0)
    var seq = generated(Int.max, f)
    assert_equal(next(seq), 1)
    assert_equal(seq.bounds()[0], Int.max - 1)
    assert_equal(counter[], 1)


def _partial(count: ArcPointer[List[Int]]) raises:
    var calls = ArcPointer[Int](0)
    var moves = ArcPointer[Int](0)

    def make() {calls, count, moves} -> LifetimeProbe:
        calls[] += 1
        return LifetimeProbe(calls[] - 1, count, moves)

    for item in generated(8, make):
        if item.id == 2:
            break
    assert_equal(calls[], 3)


def test_owned_records_drop_once() raises:
    var counts = ArcPointer(List[Int](length=8, fill=0))
    _partial(counts)
    for i in range(8):
        assert_equal(counts[][i], Int(i < 3))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
