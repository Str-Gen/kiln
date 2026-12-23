from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from std.collections import Span
from datastructures import SeedSequence


def main():
    print("size,sample,ns,checksum")
    var seed = Array[UInt32, 8](fill=0)
    for i in range(8):
        seed[i] = black_box(UInt32(i) * UInt32(2654435761) + UInt32(0x80000000))
    var seq = SeedSequence(Span(seed))
    for size in [4, 64, 624, 4096]:
        var output = List[UInt32](capacity=size)
        for _ in range(size):
            output.append(0)
        var repetitions = 65536 // size
        for sample in range(-2, 7):
            var checksum = UInt64(0)
            var start = perf_counter_ns()
            for r in range(repetitions):
                seq.generate(Span(output))
                checksum += UInt64(output[r % size])
            var elapsed = perf_counter_ns() - start
            keep(checksum)
            if sample >= 0:
                print(
                    size,
                    sample,
                    Float64(elapsed) / Float64(repetitions),
                    checksum,
                    sep=",",
                )
