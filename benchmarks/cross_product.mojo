from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import FixedVectorView, cross_product


def main() raises:
    print("n,sample,ns,checksum")
    for n in [64, 4096, 65536]:
        var state = UInt64(20261223)
        var a = List[Array[Int64, 3]](capacity=n)
        var b = List[Array[Int64, 3]](capacity=n)
        for _ in range(n):
            var x = Array[Int64, 3](fill=0)
            var y = Array[Int64, 3](fill=0)
            for i in range(3):
                state = state * 6364136223846793005 + 1442695040888963407
                x[i] = Int64((state >> 32) % 65536) - 32768
                state = state * 6364136223846793005 + 1442695040888963407
                y[i] = Int64((state >> 32) % 65536) - 32768
            a.append(x^)
            b.append(y^)
        for sample in range(-2, 7):
            var checksum = Int64(0)
            var start = perf_counter_ns()
            for i in range(65536):
                var index = black_box(i % n)
                var r = cross_product(
                    FixedVectorView(a[index]), FixedVectorView(b[index])
                )
                checksum += Int64(r[0]) + Int64(r[1]) + Int64(r[2])
            var elapsed = perf_counter_ns() - start
            keep(checksum)
            if sample >= 0:
                print(n, sample, Float64(elapsed) / 65536, checksum, sep=",")
