from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import TriangleSampler, RandomWordEngine


struct UnitSource(ImplicitlyCopyable, RandomWordEngine):
    comptime min_word = UInt64(0)
    comptime max_word = (UInt64(1) << 53) - 1
    var state: UInt64

    def __init__(out self, seed: UInt64):
        self.state = seed

    def next_word(mut self) -> UInt64:
        self.state = self.state * 6364136223846793005 + 1442695040888963407
        return self.state >> 11


def main() raises:
    print("mode,sample,ns,checksum")
    for mode in range(5):
        var law = TriangleSampler(-2, Float64(mode) - 2, 2)
        for sample in range(-2, 7):
            var engine = UnitSource(black_box(UInt64(20261223)))
            var checksum = Float64(0)
            var start = perf_counter_ns()
            for _ in range(65536):
                checksum += law.sample(engine)
            var elapsed = perf_counter_ns() - start
            keep(checksum)
            if sample >= 0:
                print(mode, sample, Float64(elapsed) / 65536, checksum, sep=",")
