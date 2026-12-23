from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import (
    XorCombineEngine,
    RandomWordEngine,
    LinearCongruentialEngine,
)


def run[
    E1: RandomWordEngine & Copyable & Deinitable,
    E2: RandomWordEngine & Copyable & Deinitable,
    //,
    s1: Int,
    s2: Int,
](a: E1, b: E2, mode: Int):
    for sample in range(-2, 7):
        var e = XorCombineEngine[E1, E2, s1, s2](a.copy(), b.copy())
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
    comptime A = LinearCongruentialEngine[
        6364136223846793005, 1442695040888963407, 0
    ]
    comptime B = LinearCongruentialEngine[48271, 0, 2147483647]
    var seed = black_box(UInt64(20261223))
    run[0, 0](A(seed), A(seed + 1), 0)
    run[63, 1](A(seed), B(seed + 1), 1)
    run[3, 7](B(seed), B(seed + 1), 2)
    run[31, 32](B(seed), A(seed + 1), 3)
