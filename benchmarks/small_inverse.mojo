from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import StaticMatrixView, small_inverse


def run[n: Int]() raises:
    var matrices = List[Array[Float64, n * n]](capacity=256)
    for seed in range(256):
        var m = Array[Float64, n * n](
            fill_with=lambda (k: Int) {imm seed}: Float64(
                (seed * (k + 3) + k * k * 7) % 7 - 3
            )
        )
        for i in range(n):
            m[n * i + i] += 16
        matrices.append(m^)
    for sample in range(-2, 7):
        var checksum = Float64(0)
        var start = perf_counter_ns()
        for i in range(4096):
            var index = black_box(i % 256)
            var inverse = small_inverse(StaticMatrixView[n, n](matrices[index]))
            for r in range(n):
                for c in range(n):
                    checksum += inverse[r][c]
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(n, sample, Float64(elapsed) / 4096, checksum, sep=",")


def main() raises:
    print("n,sample,ns,checksum")
    run[2]()
    run[3]()
    run[4]()
