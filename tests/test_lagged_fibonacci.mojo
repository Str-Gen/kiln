from std.testing import TestSuite, assert_equal
from datastructures import LaggedFibonacciEngine


def _model[bits: Int, p: Int, q: Int](seed: UInt32) raises:
    var engine = LaggedFibonacciEngine[bits, p, q](seed)
    var sequence = List[UInt64](capacity=p + 2048)
    var state = UInt64(seed) % 2147483647
    if state == 0:
        state = 1
    comptime mask = UInt64.max >> UInt64(64 - bits)
    for _ in range(p):
        state = state * 16807 % 2147483647
        var word = state
        comptime if bits > 32:
            state = state * 16807 % 2147483647
            word += state << 32
        sequence.append(word & mask)
    for i in range(2048):
        var expected = (sequence[i] + sequence[i + p - q]) & mask
        sequence.append(expected)
        assert_equal(engine.next_word(), expected)


def test_growing_sequence() raises:
    for seed in [UInt32(0), UInt32(1), UInt32(331), UInt32.max]:
        _model[8, 7, 3](seed)
        _model[32, 17, 5](seed)
        _model[48, 607, 273](seed)
        _model[64, 5, 4](seed)


def test_copy_and_skip() raises:
    for count in [0, 1, 6, 7, 8, 14, 1000]:
        var a = LaggedFibonacciEngine[8, 7, 3](331)
        var b = a.copy()
        for _ in range(count):
            _ = a.next_word()
        b.discard(UInt64(count))
        for _ in range(30):
            assert_equal(a.next_word(), b.next_word())
    var a = LaggedFibonacciEngine[64, 5, 4](1)
    var first = a.next_word()
    a.discard(123)
    a.seed(1)
    assert_equal(a.next_word(), first)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
