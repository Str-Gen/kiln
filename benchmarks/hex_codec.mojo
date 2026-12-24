"""Time owned lowercase hex and paired decoding per binary byte."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import hex_encode, hex_decode


def _sample[
    width: Int, decode: Bool
](data: ImmSpan[UInt8, _], n: Int, sample: Int) raises:
    var reps = max(4, 262144 // n)
    var checksum = UInt64(0)
    var start = perf_counter_ns()
    for _ in range(reps):
        comptime if decode:
            var bytes = hex_decode[width](black_box(data))
            keep(bytes)
            checksum += (
                UInt64(len(bytes)) + UInt64(bytes[0]) + UInt64(bytes[n - 1])
            )
        else:
            var text = hex_encode[width](black_box(data))
            keep(text)
            var chars = text.as_bytes()
            checksum += (
                UInt64(len(chars)) + UInt64(chars[0]) + UInt64(chars[2 * n - 1])
            )
    keep(checksum)
    var elapsed = perf_counter_ns() - start
    if sample >= 0:
        print(
            n,
            Int(decode),
            width,
            sample,
            Float64(elapsed) / Float64(n * reps),
            checksum,
            sep=",",
        )


def main() raises:
    print("n,mode,width,sample,ns,checksum")
    var raw = List[UInt8](capacity=1048580)
    var state = black_box(UInt64(20261223))
    for _ in range(1048580):
        state = state * 6364136223846793005 + 1442695040888963407
        raw.append(UInt8(state >> 56))
    for n in [8, 31, 64, 1025, 65539, 1048579]:
        var data = Span(raw)[1 : 1 + n]
        var encoded = String("@") + hex_encode(data)
        for sample in range(-2, 7):
            comptime for width in [1, 8, 16, 32]:
                _sample[width, False](data, n, sample)
                _sample[width, True](encoded.as_bytes()[1:], n, sample)
