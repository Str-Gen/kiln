"""Time checked offsets and spans, initialized buffers and arena reuse."""
from std.benchmark import keep
from datastructures import (
    AlignedArena,
    AlignedBuffer,
    aligned_subspan,
    checked_align_up,
    checked_align_down,
)
from value_timing import header, measure


def _group[width: Int](offsets: List[Int64]) raises:
    def run() raises {offsets} -> UInt64:
        var acc = SIMD[DType.int64, width](0)
        var i = 0
        while i <= len(offsets) - width:
            # SAFETY: the full group fits and only needs scalar alignment.
            var x = offsets.unsafe_ptr().unsafe_load[width=width](i)
            acc += checked_align_up(x, 64) + checked_align_down(x, 64)
            i += width
        var total = UInt64(acc.reduce_add())
        while i < len(offsets):
            var x = Int(offsets[i])
            total += UInt64(checked_align_up(x, 64) + checked_align_down(x, 64))
            i += 1
        return total

    for j in range(-2, 7):
        measure(0, len(offsets), width, j, run)


def _run(n: Int) raises:
    def sequence(i: Int) -> Int:
        return (i * 93073 + 101) & 1048575

    def zero(i: Int) -> UInt8:
        return 0

    var buffer = AlignedBuffer[UInt8, 64](256, init_with=zero)
    var offsets = List[Int](capacity=n)
    for i in range(n):
        offsets.append(sequence(i))
    var pool = AlignedArena[64](n * 96)

    var lanes = List[Int64](capacity=n)
    for x in offsets:
        lanes.append(Int64(x))
    _group[2](lanes)
    _group[4](lanes)
    _group[8](lanes)
    _group[16](lanes)

    def arithmetic() raises {offsets} -> UInt64:
        var total = UInt64(0)
        for x in offsets:
            total += UInt64(checked_align_up(x, 64) + checked_align_down(x, 64))
        return total

    def subspans() raises {offsets, buffer} -> UInt64:
        var total = UInt64(0)
        var data = buffer.span()
        var start = Int(data.unsafe_ptr())
        for x in offsets:
            var record = aligned_subspan(data[x & 127 :], 24, 64)
            total += UInt64(Int(record.unsafe_ptr()) - start)
        return total

    def initialize() raises {n} -> UInt64:
        var items = AlignedBuffer[Int, 64](n, init_with=sequence)
        keep(items)
        return UInt64(items.span()[n - 1])

    def arena() raises {offsets, mut pool} -> UInt64:
        var total = UInt64(0)
        for x in offsets:
            var pos = pool.reserve(1 + (x & 31), 1 << ((x >> 6) % 7))
            pool.span()[pos] = 1
            total += UInt64(pos)
        keep(pool)
        pool.rewind(0)
        return total

    for j in range(-2, 7):
        measure(0, n, 1, j, arithmetic)
        measure(1, n, 1, j, subspans)
        measure(2, n, 1, j, initialize)
        measure(3, n, 1, j, arena)


def main() raises:
    header()
    for n in [7, 65, 257, 1027, 4099]:
        _run(n)
