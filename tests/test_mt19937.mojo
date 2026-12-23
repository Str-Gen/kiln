from std.testing import TestSuite, assert_equal
from datastructures import MT19937


def test_golden() raises:
    var e = MT19937()
    var golden: Array[UInt64, 10] = [
        3499211612,
        581869302,
        3890346734,
        3586334585,
        545404204,
        4161255391,
        3922919429,
        949333985,
        2715962298,
        1323567403,
    ]
    for value in golden:
        assert_equal(e.next_word(), value)


def _tempered(var y: UInt32) -> UInt64:
    y ^= y >> 11
    y ^= (y << 7) & UInt32(0x9D2C5680)
    y ^= (y << 15) & UInt32(0xEFC60000)
    return UInt64(y ^ (y >> 18))


def test_out_of_place_model() raises:
    for seed in [UInt32(0), UInt32(1), UInt32(5489), UInt32.max]:
        var sequence = List[UInt32](capacity=3000)
        sequence.append(seed)
        for i in range(1, 624):
            var last = sequence[i - 1]
            sequence.append(
                UInt32(1812433253) * (last ^ (last >> 30)) + UInt32(i)
            )
        var engine = MT19937(seed)
        for i in range(2048):
            var combined = (sequence[i] & UInt32(0x80000000)) | (
                sequence[i + 1] & UInt32(0x7FFFFFFF)
            )
            var next = sequence[i + 397] ^ (combined >> 1)
            if combined & 1:
                next ^= UInt32(0x9908B0DF)
            sequence.append(next)
            assert_equal(engine.next_word(), _tempered(next))


def test_copy_and_skip() raises:
    for count in [0, 1, 623, 624, 625, 1247, 1248, 1249, 10000]:
        var a = MT19937(20261223)
        var b = a.copy()
        for _ in range(count):
            _ = a.next_word()
        b.discard(UInt64(count))
        for _ in range(128):
            assert_equal(a.next_word(), b.next_word())
    var a = MT19937(1)
    var first = a.next_word()
    a.discard(123)
    a.seed(1)
    assert_equal(a.next_word(), first)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
