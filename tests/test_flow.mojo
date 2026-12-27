from std.testing import TestSuite, assert_equal
from std.iter import map
from std.memory import ArcPointer
from datastructures import flow, compose, transformed, generated


def test_map_and_nested_pipeline() raises:
    var samples: List[Int] = [-9, 7, 0, 23, 51]

    def add(var x: Int) -> Int:
        return x + 7

    def halve(var x: Int) -> Float64:
        return Float64(x) / 2

    def scale(var x: Float64) -> Int:
        return Int(x * 4)

    var one = flow(flow(add, halve), scale)
    var two = compose(scale, compose(halve, add))
    var it = transformed(samples, one^)
    for x in map(samples, two^):
        assert_equal(next(it), x)


def test_lazy_consumer_break_and_capture() raises:
    var calls = ArcPointer[Int](0)
    var base = 19

    def source() {calls} -> Int:
        calls[] += 1
        return calls[]

    def shift(var x: Int) {base} -> Int:
        return base + x

    var f = flow(shift, lambda (x: Int) -> Int: x * 2)
    var a = transformed(generated(100, source), f^)
    assert_equal(calls[], 0)
    assert_equal(next(a), 40)
    assert_equal(next(a), 42)
    assert_equal(calls[], 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()


def _packed[w: Int]() raises:
    comptime V = SIMD[DType.int32, w]

    def scale(var x: V) -> V:
        return x * 5

    def add(var x: V) -> V:
        return x + 9

    var g = flow(add, scale)
    var f = compose(add, scale)
    var values = V(0)
    for i in range(w):
        values[i] = Int32(i - 5)
    var result = g(values)
    var other = f(values)
    for i in range(w):
        assert_equal(result[i], Int32((i + 4) * 5))
        assert_equal(other[i], Int32((i - 5) * 5 + 9))


def test_packed() raises:
    comptime for w in [1, 2, 4, 8]:
        _packed[w]()
