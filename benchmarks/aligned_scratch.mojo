"""Compare reuse, incremental growth and scans after whole-element alignment."""
from std.benchmark import keep
from std.collections import ImmSpan
from datastructures import AlignedScratch, ScratchGrowth, alignment_window
from value_timing import header, measure

comptime Row = AlignedScratch[UInt32, 64]


def _sequence(i: Int) -> UInt32:
    return UInt32(17 * i + 3)


def _sum[width: Int](data: ImmSpan[UInt32, _]) -> UInt64:
    var w = alignment_window[4 * width](data)
    var total = UInt32(0)
    for i in range(w.prefix):
        total += data[i] * data[i]
    var acc = SIMD[DType.uint32, width](0)
    var stop = w.prefix + w.body
    for i in range(w.prefix, stop, width):
        # SAFETY: the aligned body starts on the promised boundary
        # and holds only full vectors of initialized UInt32 elements.
        var v = data.unsafe_ptr().unsafe_load[width=width, alignment=4 * width](
            i
        )
        acc += v * v
    total += acc.reduce_add()
    for i in range(stop, len(data)):
        total += data[i] * data[i]
    return UInt64(total)


def _incremental[policy: ScratchGrowth](n: Int) raises -> UInt64:
    var row = Row(0)
    while len(row) < n:
        var count = min(17, n - len(row))
        row.reserve[policy](len(row) + count)
        row.extend(count, init_with=_sequence)
    keep(row.span())
    return _sum[1](row.span())


def _read[width: Int](row: Row) raises:
    var n = len(row) - 1

    def shifted() raises {row} -> UInt64:
        return _sum[width](row.span()[1:])

    def aligned() raises {row} -> UInt64:
        return _sum[width](row.span()[: len(row) - 1])

    var reps = max(1, 32768 // n)
    for sample in range(-2, 7):
        measure(4, n, width, sample, shifted, repetitions=reps)
        measure(5, n, width, sample, aligned, repetitions=reps)


def _run(n: Int) raises:
    var row = Row(n + 1)

    def fresh() raises {n} -> UInt64:
        var next = Row(n)
        next.extend(n, init_with=_sequence)
        keep(next.span())
        return _sum[1](next.span())

    def reuse() raises {mut row, n} -> UInt64:
        row.clear()
        row.extend(n, init_with=_sequence)
        keep(row.span())
        return _sum[1](row.span())

    def exact() raises {n} -> UInt64:
        return _incremental[ScratchGrowth.exact](n)

    def geometric() raises {n} -> UInt64:
        return _incremental[ScratchGrowth.geometric](n)

    var reps = max(1, 4096 // n)
    for sample in range(-2, 7):
        measure(0, n, 1, sample, fresh, repetitions=reps)
        measure(1, n, 1, sample, reuse, repetitions=reps)
        if n <= 4099:
            measure(2, n, 1, sample, exact, repetitions=reps)
            measure(3, n, 1, sample, geometric, repetitions=reps)
    row.clear()
    row.extend(n + 1, init_with=_sequence)
    keep(row.span())
    comptime for width in [1, 4, 8, 16]:
        _read[width](row)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        _run(n)
