from std.testing import TestSuite, assert_equal
from datastructures import (
    DiscardBlockEngine,
    RandomWordEngine,
    LinearCongruentialEngine,
    MT19937,
)


struct Counter(ImplicitlyCopyable, RandomWordEngine):
    comptime min_word = UInt64(0)
    comptime max_word = UInt64.max
    var count: UInt64

    def __init__(out self):
        self.count = 0

    def next_word(mut self) -> UInt64:
        var value = self.count
        self.count += 1
        return value


def _next[E: RandomWordEngine](mut engine: E) -> UInt64:
    return engine.next_word()


def test_exact_counts() raises:
    var a = DiscardBlockEngine[Counter, 7, 3](Counter())
    assert_equal(a.base().count, UInt64(0))
    for i in range(100):
        assert_equal(_next(a), UInt64(i // 3 * 7 + i % 3))
        assert_equal(a.base().count, UInt64(i // 3 * 7 + i % 3 + 1))
    var b = DiscardBlockEngine[Counter, 5, 1](Counter())
    var c = DiscardBlockEngine[Counter, 5, 5](Counter())
    for i in range(20):
        assert_equal(b.next_word(), UInt64(i * 5))
        assert_equal(c.next_word(), UInt64(i))


def test_hand_stepped() raises:
    comptime E = LinearCongruentialEngine[48271, 0, 2147483647]
    var a = DiscardBlockEngine[E, 24, 10](E(123))
    var model = E(123)
    for i in range(256):
        if i != 0 and i % 10 == 0:
            model.discard(14)
        assert_equal(a.next_word(), model.next_word())
    var b = a.copy()
    var c = a.copy()
    b.discard(51)
    for _ in range(51):
        _ = c.next_word()
    for _ in range(20):
        assert_equal(b.next_word(), c.next_word())
    assert_equal(a.next_word(), model.next_word())


def test_nested_trait() raises:
    var a = DiscardBlockEngine[MT19937, 7, 3](MT19937(1))
    var b = DiscardBlockEngine[DiscardBlockEngine[MT19937, 7, 3], 4, 2](
        a.copy()
    )
    for i in range(100):
        if i != 0 and i % 2 == 0:
            a.discard(2)
        assert_equal(b.next_word(), a.next_word())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
