"""Split offset byte spans with sparse and dense separators."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import split_bytes


def _sample[compress: Bool](data: ImmSpan[UInt8, _], mode: Int, sample: Int):
    var n = len(data)
    var reps = max(3, 131072 // n)
    comptime for width in [1, 8, 16, 32, 64]:
        var checksum = UInt64(0)
        var start = perf_counter_ns()
        for _ in range(reps):
            var fields = split_bytes[width, compress](black_box(data), 44)
            keep(fields)
            checksum += UInt64(
                len(fields) + fields[0].stop + fields[len(fields) - 1].start
            )
        keep(checksum)
        var elapsed = perf_counter_ns() - start
        if sample >= 0:
            print(
                n,
                mode + 4 * Int(compress),
                width,
                sample,
                Float64(elapsed) / Float64(reps),
                checksum,
                sep=",",
            )


def main():
    print("n,mode,width,sample,ns,checksum")
    for n in [7, 31, 97, 1025, 65539]:
        for mode in range(4):
            var input = List[UInt8](length=n + 1, fill=120)
            for i in range(n):
                if (
                    (mode == 1 and i % 31 == 0)
                    or (mode == 2 and i % 8 != 0)
                    or mode == 3
                ):
                    input[1 + i] = 44
            for sample in range(-2, 7):
                _sample[False](Span(input)[1:], mode, sample)
                _sample[True](Span(input)[1:], mode, sample)
