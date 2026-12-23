from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import FaureSequence


def run[d: Int](mode: Int) raises:
    for sample in range(-2, 7):
        var e = FaureSequence[d]()
        e.seek(black_box(UInt64(17)))
        var checksum = Float64(0)
        var start = perf_counter_ns()
        for _ in range(4096):
            var p = e.next_point()
            for k in range(d):
                checksum += p[k]
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(mode, sample, Float64(elapsed) / 4096, checksum, sep=",")


def main() raises:
    print("mode,sample,ns,checksum")
    run[1](0)
    run[2](1)
    run[3](2)
    run[8](3)
