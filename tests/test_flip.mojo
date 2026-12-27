from std.testing import TestSuite, assert_equal
from std.memory import ArcPointer
from datastructures import flip
from lifetime_probe import LifetimeProbe


def test_distinct_types_and_double_flip() raises:
    def divide(var x: Float64, var y: Int) -> Float64:
        return x / Float64(y)

    var flipped = flip(divide)
    var twice = flip(flip(divide))
    for i in range(1, 33):
        var x = Float64(i * 9 + 1)
        assert_equal(flipped(i, x), divide(x, i))
        assert_equal(twice(x, i), divide(x, i))


def test_transfer_both_arguments() raises:
    var counts = ArcPointer(List[Int](length=2, fill=0))
    var moves = ArcPointer[Int](0)

    def combine(var a: LifetimeProbe, var b: LifetimeProbe) -> Int:
        return 10 * a.id + b.id

    var f = flip(combine)
    assert_equal(
        f(LifetimeProbe(0, counts, moves), LifetimeProbe(1, counts, moves)), 10
    )
    assert_equal(counts[][0], 1)
    assert_equal(counts[][1], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
