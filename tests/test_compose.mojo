from std.testing import TestSuite, assert_equal
from std.memory import ArcPointer
from datastructures import compose
from lifetime_probe import LifetimeProbe


def test_nested_and_typed() raises:
    def magnitude(var x: Int) -> Float64:
        return Float64(abs(x)) / 4

    def times(var x: Float64) -> Int:
        return Int(x * 100)

    def label(var x: Int) -> String:
        return String("n=") + String(x)

    var f = compose(label, compose(times, magnitude))
    for k in range(-73, 88):
        assert_equal(f(k), label(times(magnitude(k))))


def test_side_effect_order() raises:
    var trace = ArcPointer(List[Int]())

    def start(var x: Int) {trace} -> Int:
        trace[].append(x)
        return x + 1

    def finish(var x: Int) {trace} -> Int:
        trace[].append(x * 10)
        return -x

    var g = compose(finish, start)
    assert_equal(len(trace[]), 0)
    assert_equal(g(1), -2)
    assert_equal(g(3), -4)
    var expected: List[Int] = [1, 20, 3, 40]
    assert_equal(trace[], expected)


def test_move_only_intermediate() raises:
    var counts = ArcPointer(List[Int](length=9, fill=0))
    var moves = ArcPointer[Int](0)

    def make(var n: Int) {counts, moves} -> LifetimeProbe:
        return LifetimeProbe(n, counts, moves)

    def take(var p: LifetimeProbe) -> Int:
        return p.id

    var f = compose(take, make)
    for i in range(9):
        assert_equal(f(i), i)
        assert_equal(counts[][i], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
