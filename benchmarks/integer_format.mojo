"""Time UInt64 conversion into caller storage at several alignments."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import format_integer


def _sample[
    width: Int
](values: ImmSpan[UInt64, _], base: Int, mode: Int, sample: Int) raises:
    var buffer = List[UInt8](length=72, fill=0)
    var checksum = UInt64(0)
    var start = perf_counter_ns()
    for i in range(len(values)):
        var offset = 1 + i % 8
        var n = format_integer[width](
            values[i], Span(buffer)[offset : offset + 64], base
        )
        keep(buffer)
        checksum += (
            UInt64(n) + UInt64(buffer[offset]) + UInt64(buffer[offset + n - 1])
        )
    keep(checksum)
    var elapsed = perf_counter_ns() - start
    if sample >= 0:
        print(
            base,
            mode,
            width,
            sample,
            Float64(elapsed) / Float64(len(values)),
            checksum,
            sep=",",
        )


def main() raises:
    print("base,mode,width,sample,ns,checksum")
    for mode in range(2):
        var values = List[UInt64](capacity=32768)
        var state = black_box(UInt64(20261223))
        for _ in range(32768):
            state = state * 6364136223846793005 + 1442695040888963407
            values.append(state % 1000 if mode == 0 else state)
        for base in [2, 7, 8, 10, 16, 36]:
            for sample in range(-2, 7):
                comptime for width in [1, 8, 16, 32]:
                    _sample[width](values, base, mode, sample)
