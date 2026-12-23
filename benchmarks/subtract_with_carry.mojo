from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import SubtractWithCarryEngine


def run[bits: Int, p: Int, q: Int](mode: Int):
    for sample in range(-2, 7):
        var engine = SubtractWithCarryEngine[bits, p, q](
            black_box(UInt32(20261223))
        )
        var checksum = UInt64(0)
        var start = perf_counter_ns()
        for _ in range(65536):
            checksum += engine.next_word()
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(mode, sample, Float64(elapsed) / 65536, checksum, sep=",")


def main():
    print("mode,sample,ns,checksum")
    run[1, 3, 1](0)
    run[24, 24, 10](1)
    run[48, 12, 5](2)
    run[63, 7, 3](3)
