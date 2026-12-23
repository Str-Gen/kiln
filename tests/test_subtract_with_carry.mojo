from std.testing import TestSuite, assert_equal
from datastructures import SubtractWithCarryEngine


def _model[bits: Int, p: Int, q: Int](seed: UInt32) raises:
    var engine = SubtractWithCarryEngine[bits, p, q](seed)
    var sequence = List[UInt64](capacity=p + 2048)
    var state = UInt64(19780503 if seed == 0 else seed) % 2147483563
    if state == 0:
        state = 1
    comptime mask = UInt64.max >> UInt64(64 - bits)
    comptime Wide = SIMD[DType.int128, 1]
    comptime modulus = Wide(1) << Wide(bits)
    for _ in range(p):
        state = state * 40014 % 2147483563
        var word = state
        comptime if bits > 32:
            state = state * 40014 % 2147483563
            word += state << 32
        sequence.append(word & mask)
    var carry = Wide(sequence[p - 1] == 0)
    for i in range(2048):
        var delta = Wide(sequence[i + p - q]) - Wide(sequence[i]) - carry
        carry = Wide(0)
        if delta < 0:
            delta += modulus
            carry = Wide(1)
        var expected = UInt64(delta)
        sequence.append(expected)
        assert_equal(engine.next_word(), expected)


def test_growing_sequence() raises:
    for seed in [UInt32(0), UInt32(1), UInt32(19780503), UInt32.max]:
        _model[1, 3, 1](seed)
        _model[24, 24, 10](seed)
        _model[48, 12, 5](seed)
        _model[64, 7, 3](seed)


def test_copy_and_skip() raises:
    for count in [0, 1, 23, 24, 25, 48, 1000]:
        var a = SubtractWithCarryEngine[24, 24, 10]()
        var b = a.copy()
        for _ in range(count):
            _ = a.next_word()
        b.discard(UInt64(count))
        for _ in range(30):
            assert_equal(a.next_word(), b.next_word())
    var a = SubtractWithCarryEngine[64, 7, 3](0)
    var first = a.next_word()
    a.discard(123)
    a.seed(19780503)
    assert_equal(a.next_word(), first)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
