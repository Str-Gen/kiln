from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import MT19937


def main():
    print("sample,ns,checksum")
    for sample in range(-2, 7):
        var engine = MT19937(black_box(UInt32(20261223)))
        var checksum = UInt64(0)
        var start = perf_counter_ns()
        for _ in range(65536):
            checksum += engine.next_word()
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(sample, Float64(elapsed) / 65536, checksum, sep=",")
