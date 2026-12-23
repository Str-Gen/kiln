from std.testing import TestSuite, assert_equal
from datastructures import (
    ShuffleOrderEngine,
    LinearCongruentialEngine,
    RandomWordEngine,
    MT19937,
)


def _model[
    E: RandomWordEngine & Copyable & Deinitable, //, k: Int
](var base: E) raises:
    var a = ShuffleOrderEngine[E, k](base.copy())
    var table = List[UInt64](capacity=k)
    for _ in range(k):
        table.append(base.next_word())
    var selector = base.next_word()
    for _ in range(1024):
        var offset = selector - E.min_word
        var remainder = UInt64(0)
        var index = 0
        for _ in range(k):
            comptime if E.max_word - E.min_word == UInt64.max:
                var next = remainder + offset
                index += Int(next < remainder)
                remainder = next
            else:
                comptime size = E.max_word - E.min_word + 1
                if remainder >= size - offset:
                    remainder -= size - offset
                    index += 1
                else:
                    remainder += offset
        selector = table[index]
        table[index] = base.next_word()
        assert_equal(a.next_word(), selector)
    var b = a.copy()
    b.discard(123)
    for _ in range(123):
        _ = a.next_word()
    for _ in range(128):
        assert_equal(a.next_word(), b.next_word())


def test_model() raises:
    _model[1](MT19937(1))
    _model[97](LinearCongruentialEngine[16807, 0, 2147483647](1))
    _model[13](
        LinearCongruentialEngine[6364136223846793005, 1442695040888963407, 0](1)
    )
    _model[13](
        LinearCongruentialEngine[
            6364136223846793005, 1442695040888963407, 18446744073709551557
        ](1)
    )


struct Counter(ImplicitlyCopyable, RandomWordEngine):
    comptime min_word = UInt64(10)
    comptime max_word = UInt64(13)
    var count: Int

    def __init__(out self):
        self.count = 0

    def next_word(mut self) -> UInt64:
        var value = UInt64(10 + self.count % 4)
        self.count += 1
        return value


def test_exact_draws() raises:
    var e = ShuffleOrderEngine[Counter, 3](Counter())
    assert_equal(e.base().count, 4)
    assert_equal(e.next_word(), UInt64(12))
    assert_equal(e.base().count, 5)
    assert_equal(e.next_word(), UInt64(11))
    assert_equal(e.base().count, 6)
    _model[3](Counter())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
