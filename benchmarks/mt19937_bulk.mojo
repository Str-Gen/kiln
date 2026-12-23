"""Fill offset chunks in one stream. Width zero denotes scalar next_word."""

from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import MT19937


def _sample[width: Int](chunk: Int, sample: Int):
    var n = (262144 // chunk) * chunk
    var buffer = List[UInt32](length=n + 2, fill=UInt32.max)
    var engine = MT19937(black_box(UInt32(20261223)))
    var start = perf_counter_ns()
    for i in range(1, n + 1, chunk):
        var dest = Span(buffer)[i : i + chunk]
        comptime if width == 0:
            for j in range(chunk):
                dest[j] = UInt32(engine.next_word())
        else:
            engine.fill[width](dest)
    keep(buffer)
    keep(engine)
    var elapsed = perf_counter_ns() - start
    var checksum = UInt64(0)
    for i in range(1, n + 1):
        checksum += UInt64(buffer[i])
    if sample >= 0:
        print(
            chunk,
            width,
            sample,
            Float64(elapsed) / Float64(n),
            checksum,
            engine.next_word(),
            sep=",",
        )


def main():
    print("chunk,width,sample,ns,checksum,next")
    for chunk in [1, 7, 32, 623, 624, 625, 65537]:
        for sample in range(-2, 7):
            comptime for width in [0, 1, 4, 8, 16]:
                _sample[width](chunk, sample)
