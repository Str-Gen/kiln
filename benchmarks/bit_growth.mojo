"""Time individual bit growth, draining, packed append and overlap queries."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from datastructures import BitOrder, DynamicBitSet
from value_timing import header, measure


def sample_bits(bits: DynamicBitSet) raises -> UInt64:
    keep(bits)
    var s = UInt64(len(bits))
    s = 2 * s + UInt64(bits.test(0))
    s = 2 * s + UInt64(bits.test(len(bits) // 2))
    s = 2 * s + UInt64(bits.test(len(bits) - 1))
    return s


def individual(words: ImmSpan[UInt64, _]) raises:
    var n = len(words)
    var reps = max(1, 2048 // n)

    def push() raises {words} -> UInt64:
        var bits = DynamicBitSet()
        for word in words:
            for j in range(64):
                bits.push_back(Bool((word >> UInt64(j)) & 1))
        return sample_bits(bits)

    var source = DynamicBitSet()
    source.append_blocks(words)
    for sample in range(-2, 7):
        measure(0, n, 1, sample, push, repetitions=reps)
        var pool = List[DynamicBitSet](length=reps, fill=source)
        var cursor = 0

        def drain() raises {mut pool, mut cursor} -> UInt64:
            ref bits = pool[cursor]
            cursor += 1
            var total = UInt64(0)
            while len(bits):
                total = total * 65599 + UInt64(bits.pop_back())
            return total

        measure(1, n, 1, sample, drain, repetitions=reps)


def append[width: Int, mode: Int](words: ImmSpan[UInt64, _]) raises:
    var n = len(words)
    var reps = max(2, 65536 // n)

    def pack() raises {words} -> UInt64:
        var bits = DynamicBitSet(0 if mode == 2 else 13, True)
        comptime if mode == 4:
            bits.append_blocks[width](words, BitOrder.msb_first)
        else:
            bits.append_blocks[width](words)
        return sample_bits(bits)

    for sample in range(-2, 7):
        measure(mode, n, width, sample, pack, repetitions=reps)


def query[width: Int](n: Int, mode: Int) raises:
    var a = DynamicBitSet(64 * n - 3, True)
    var b = DynamicBitSet(len(a) + 71)
    b.set(len(a))
    if mode == 5:
        b.set(0)
    elif mode == 6:
        b.set(len(a) - 1)
    var reps = 65536 if mode == 5 else max(4, 262144 // n)

    def overlap() {a, b} -> UInt64:
        return UInt64(black_box(a).intersects[width](black_box(b)))

    for sample in range(-2, 7):
        measure(mode, n, width, sample, overlap, repetitions=reps)


def main() raises:
    header()
    for n in [1, 17, 257, 4099, 65539]:
        var words = List[UInt64](capacity=n + 1)
        var s = UInt64(20261230)
        words.append(11)
        for _ in range(n):
            s = s * 6364136223846793005 + 1442695040888963407
            words.append(s)
        var src = ImmSpan(words)[1:]
        individual(src)
        comptime for p in range(7):
            comptime width = 1 << p
            comptime for mode in range(2, 5):
                append[width, mode](src)
            for mode in range(5, 8):
                query[width](n, mode)
