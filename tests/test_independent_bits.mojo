from std.testing import TestSuite, assert_equal
from datastructures import (
    IndependentBitsEngine,
    random_bits,
    RandomWordEngine,
    LinearCongruentialEngine,
    MT19937,
)


struct Script(ImplicitlyCopyable, RandomWordEngine):
    comptime min_word = UInt64(10)
    comptime max_word = UInt64(15)
    var count: Int

    def __init__(out self):
        self.count = 0

    def next_word(mut self) -> UInt64:
        var words: Array[UInt64, 6] = [15, 14, 13, 12, 11, 10]
        var value = words[self.count % 6]
        self.count += 1
        return value


def test_rejections_and_chunks() raises:
    # Four accepted symbols in a six-word alphabet. Three-bit output
    # uses one one-bit chunk then one two-bit chunk.
    var a = IndependentBitsEngine[Script, 3](Script())
    assert_equal(a.next_word(), UInt64(7))
    assert_equal(a.base().count, 3)
    assert_equal(a.next_word(), UInt64(1))
    assert_equal(a.base().count, 5)
    var raw = Script()
    assert_equal(random_bits[3](raw), UInt64(7))
    assert_equal(raw.count, 3)
    var b = IndependentBitsEngine[Script, 2](Script())
    for i in range(12):
        assert_equal(b.next_word(), UInt64(3 - i % 4))
    assert_equal(b.base().count, 18)


def test_full_width_and_power_of_two() raises:
    comptime E = LinearCongruentialEngine[
        6364136223846793005, 1442695040888963407, 0
    ]
    var base = E(1)
    var full = IndependentBitsEngine[E, 64](base.copy())
    var small = IndependentBitsEngine[E, 7](base.copy())
    for _ in range(128):
        var word = base.next_word()
        assert_equal(full.next_word(), word)
        assert_equal(small.next_word(), word & 127)
    var m = MT19937(1)
    var pair = IndependentBitsEngine[MT19937, 64](m.copy())
    for _ in range(128):
        var first = m.next_word()
        var second = m.next_word()
        assert_equal(pair.next_word(), (first << 32) | second)


def test_copy_skip_and_nesting() raises:
    comptime E = LinearCongruentialEngine[48271, 0, 2147483647]
    var a = IndependentBitsEngine[E, 53](E(123))
    var b = a.copy()
    b.discard(123)
    for _ in range(123):
        _ = a.next_word()
    for _ in range(128):
        assert_equal(a.next_word(), b.next_word())
    var c = IndependentBitsEngine[IndependentBitsEngine[E, 53], 7](a.copy())
    for _ in range(128):
        assert_equal(c.next_word(), a.next_word() & 127)


struct PairEngine(ImplicitlyCopyable, RandomWordEngine):
    comptime min_word = UInt64(10)
    comptime max_word = UInt64(15)
    var first: UInt64
    var second: UInt64
    var count: Int

    def __init__(out self, first: UInt64, second: UInt64):
        self.first = first
        self.second = second
        self.count = 0

    def next_word(mut self) -> UInt64:
        var value = self.first if self.count == 0 else self.second
        self.count += 1
        return value


def test_exact_accepted_mass() raises:
    # In a six-symbol source, the one-bit chunk accepts six symbols and
    # the two-bit chunk accepts four. Their 24 equally probable accepted
    # pairs produce precisely three occurrences of each three-bit result.
    var counts = Array[Int, 8](fill=0)
    for first in range(10, 16):
        for second in range(10, 14):
            var source = PairEngine(UInt64(first), UInt64(second))
            var word = random_bits[3](source)
            counts[Int(word)] += 1
            assert_equal(source.count, 2)
    for count in counts:
        assert_equal(count, 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
