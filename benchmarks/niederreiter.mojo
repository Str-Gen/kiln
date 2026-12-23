from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import NiederreiterSequence


def run[d: Int, w: Int](mode: Int) raises:
    for sample in range(-2, 7):
        var e = NiederreiterSequence[d, w]()
        e.seek(black_box(UInt64(17)))
        var checksum = UInt64(0)
        var start = perf_counter_ns()
        for _ in range(32768):
            var p = e.next_point()
            for k in range(d):
                checksum += p[k]
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(mode, sample, Float64(elapsed) / 32768, checksum, sep=",")


def main() raises:
    print("mode,sample,ns,checksum")
    run[1, 16](0)
    run[2, 32](1)
    run[4, 64](2)
    run[8, 64](3)
    run[16, 64](4)
    run[32, 64](5)
    run[64, 64](6)
