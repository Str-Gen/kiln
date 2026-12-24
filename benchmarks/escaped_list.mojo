"""Measure owned escaped-list decoding, including the field allocations."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import decode_escaped_fields, decode_escaped_list


@inline(.always)
def _observe(field: ImmSpan[UInt8, _]) -> UInt64:
    if not len(field):
        return 0
    return UInt64(len(field)) + UInt64(field[0]) + UInt64(field[len(field) - 1])


def _sample[
    packed: Bool
](data: ImmSpan[UInt8, _], mode: Int, sample: Int) raises:
    var n = len(data)
    var reps = max(3, 65536 // n)
    comptime for width in [1, 8, 16, 32, 64]:
        var checksum = UInt64(0)
        var start = perf_counter_ns()
        for _ in range(reps):
            comptime if packed:
                var together = decode_escaped_fields[width](black_box(data))
                keep(together)
                checksum += UInt64(len(together))
                for i in range(len(together)):
                    checksum += _observe(together[i])
            else:
                var separate = decode_escaped_list[width](black_box(data))
                keep(separate)
                checksum += UInt64(len(separate))
                for field in separate:
                    checksum += _observe(Span(field))
        keep(checksum)
        var elapsed = perf_counter_ns() - start
        if sample >= 0:
            print(
                n,
                mode + 4 * Int(packed),
                width,
                sample,
                Float64(elapsed) / Float64(reps),
                checksum,
                sep=",",
            )


def main() raises:
    print("n,mode,width,sample,ns,checksum")
    var block = StringSpan('"x,y",a\\,b\\nc\\\\,').as_bytes()
    for n in [7, 31, 97, 1025, 65539]:
        for mode in range(4):
            var input = List[UInt8](length=n + 1, fill=120)
            for i in range(n):
                if (mode == 1 and i % 31 == 0) or (mode == 3 and i % 2 == 0):
                    input[1 + i] = 44
                elif mode == 2 and i < n - (n % len(block)):
                    input[1 + i] = block[i % len(block)]
            for sample in range(-2, 7):
                _sample[False](Span(input)[1:], mode, sample)
                _sample[True](Span(input)[1:], mode, sample)
