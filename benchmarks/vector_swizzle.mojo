from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import FixedVectorView, assign_swizzle


def main() raises:
    print("sample,ns,checksum")
    for sample in range(-2, 7):
        var data: Array[Int64, 3] = [11, 22, 33]
        var view = FixedVectorView(data)
        var checksum = Int64(0)
        var start = perf_counter_ns()
        for _ in range(65536):
            assign_swizzle[2, 0, 1](view)
            checksum += black_box(view.read(0))
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(sample, Float64(elapsed) / 65536, checksum, sep=",")
