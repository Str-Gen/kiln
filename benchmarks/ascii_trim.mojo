"""Time borrowed views per field. Width zero denotes StringSpan.strip."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import trim_ascii


def _sample[width: Int](data: ImmSpan[UInt8, _], pad: Int, sample: Int):
    var reps = max(16, 1048576 // len(data))
    var checksum = UInt64(0)
    var start = perf_counter_ns()
    for _ in range(reps):
        var field = black_box(data)
        comptime if width == 0:
            # SAFETY: the source consists only of ASCII bytes.
            var result = StringSpan(unsafe_from_utf8=field).strip()
            keep(result)
            checksum += UInt64(result.byte_length())
        else:
            var result = trim_ascii[width](field)
            keep(result)
            checksum += UInt64(len(result))
    keep(checksum)
    var elapsed = perf_counter_ns() - start
    if sample >= 0:
        print(
            len(data),
            pad,
            width,
            sample,
            Float64(elapsed) / Float64(reps),
            checksum,
            sep=",",
        )


def main():
    print("n,pad,width,sample,ns,checksum")
    for n in [19, 65, 513, 4097, 65539]:
        for pad in [0, 5, n // 3, n]:
            var bytes = List[UInt8](length=n + 1, fill=120)
            for i in range(pad):
                bytes[1 + i] = UInt8(9 + i % 5)
                bytes[n - i] = 32
            for sample in range(-2, 7):
                comptime for width in [0, 1, 8, 16, 32, 64]:
                    _sample[width](Span(bytes)[1:], pad, sample)
