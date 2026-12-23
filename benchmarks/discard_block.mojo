from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import (
    DiscardBlockEngine,
    RandomWordEngine,
    LinearCongruentialEngine,
    MT19937,
)


def run[
    E: RandomWordEngine & Copyable & Deinitable, //, p: Int, q: Int
](base: E, mode: Int):
    for sample in range(-2, 7):
        var engine = DiscardBlockEngine[E, p, q](base.copy())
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
    run[7, 3](MT19937(black_box(UInt32(20261223))), 0)
    run[24, 10](
        LinearCongruentialEngine[48271, 0, 2147483647](
            black_box(UInt64(20261223))
        ),
        1,
    )
    run[5, 5](MT19937(black_box(UInt32(20261223))), 2)
    run[5, 1](MT19937(black_box(UInt32(20261223))), 3)
