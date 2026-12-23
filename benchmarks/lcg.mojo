from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import LinearCongruentialEngine


def run[a: UInt64, c: UInt64, m: UInt64](mode: Int):
    for sample in range(-2, 7):
        var e = LinearCongruentialEngine[a, c, m](black_box(UInt64(20261223)))
        var checksum = UInt64(0)
        var start = perf_counter_ns()
        for _ in range(65536):
            checksum += e.next_word()
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(mode, sample, Float64(elapsed) / 65536, checksum, sep=",")


def main():
    print("mode,sample,ns,checksum")
    run[48271, 0, 2147483647](0)
    run[3, 5, 31](1)
    run[6364136223846793005, 1442695040888963407, 0](2)
    run[6364136223846793005, 1442695040888963407, 18446744073709551557](3)
