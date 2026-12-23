from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import FixedVectorView


def run[n: Int]() raises:
    var data = Array[Int64, n](fill_with=lambda i: Int64(i * 7 - 3))
    var view = FixedVectorView(data)
    for variant in range(2):
        for sample in range(-2, 7):
            var checksum = Int64(0)
            var start = perf_counter_ns()
            for i in range(65536):
                var index = black_box(i % n)
                if variant == 0:
                    checksum += view.read(index)
                else:
                    checksum += data[index]
            var elapsed = perf_counter_ns() - start
            keep(checksum)
            if sample >= 0:
                print(
                    n,
                    variant,
                    sample,
                    Float64(elapsed) / 65536,
                    checksum,
                    sep=",",
                )


def main() raises:
    print("n,variant,sample,ns,checksum")
    run[3]()
    run[16]()
    run[64]()
