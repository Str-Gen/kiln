from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BuilderError, SequenceBuilder


def test_repeated_values_and_prefix() raises:
    var prefix: List[List[Int]] = [[1], [2, 3]]
    var b = SequenceBuilder[List[Int]](5, prefix^)
    var v: List[Int] = [7]
    b.repeat(2, v)
    b.repeat(0, v)
    v.append(9)
    b.repeat(1, v)
    assert_equal(b.remaining(), 0)
    var data = b^.finish()
    data[2].append(11)
    var expected: List[List[Int]] = [[1], [2, 3], [7, 11], [7], [7, 9]]
    assert_equal(data, expected)


def test_invalid_and_overflow() raises:
    with assert_raises(error=BuilderError.invalid_count):
        _ = SequenceBuilder[Int](-1)
    with assert_raises(error=BuilderError.capacity_exceeded):
        _ = SequenceBuilder[Int](Int.max)
    with assert_raises(error=BuilderError.capacity_exceeded):
        var x: List[Int] = [1, 2]
        _ = SequenceBuilder[Int](1, x^)
    var b = SequenceBuilder[Int](3)
    b.repeat(1, 9)
    for count in [-1, Int.min]:
        with assert_raises(error=BuilderError.invalid_count):
            b.repeat(count, 7)
    for count in [3, Int.max]:
        with assert_raises(error=BuilderError.capacity_exceeded):
            b.repeat(count, 8)
    assert_equal(len(b), 1)
    assert_equal(b.remaining(), 2)
    b.repeat(2, 7)
    var x: List[Int] = [9, 7, 7]
    assert_equal(b^.finish(), x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
