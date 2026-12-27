from std.testing import TestSuite, assert_equal
from std.memory import ArcPointer
from datastructures import partial, compose, transformed
from lifetime_probe import LifetimeProbe


def test_independent_bindings_and_composition() raises:
    def prepend(prefix: String, var n: Int) -> String:
        return prefix + String(n)

    def twice(var x: Int) -> Int:
        return x * 2

    var first = partial(prepend, String("a:"))
    var other = compose(partial(prepend, String("b:")), twice)
    for i in range(11):
        assert_equal(first(i), String("a:") + String(i))
        assert_equal(other(i), String("b:") + String(i * 2))


def _bind(counts: ArcPointer[List[Int]]) raises:
    var moves = ArcPointer[Int](0)

    def mark(context: LifetimeProbe, var value: Int) -> Int:
        return context.id + value

    var bound = partial(mark, LifetimeProbe(2, counts, moves))
    var data: List[Int] = [3, 5, 8, 13]
    var it = transformed(data, bound^)
    assert_equal(next(it), 5)
    assert_equal(counts[][2], 0)
    assert_equal(next(it), 7)


def test_owned_context_dropped_once() raises:
    var counts = ArcPointer(List[Int](length=3, fill=0))
    _bind(counts)
    assert_equal(counts[][2], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
