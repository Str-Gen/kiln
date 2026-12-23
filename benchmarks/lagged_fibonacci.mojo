from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import LaggedFibonacciEngine


def run[bits: Int, p: Int, q: Int](mode: Int):
    for sample in range(-2, 7):
        var engine = LaggedFibonacciEngine[bits, p, q](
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
    run[8, 7, 3](0)
    run[32, 17, 5](1)
    run[48, 607, 273](2)
    run[64, 5, 4](3)
