from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import MatrixView, MinorMatrixView


def run[r: Int, c: Int]() raises:
    comptime rows = 3 - Int(r >= 0)
    comptime cols = 4 - Int(c >= 0)
    var data = Array[Int64, 12](fill_with=lambda i: Int64(i - 3))
    var matrix = MatrixView(Span(data), 3, 4)
    var minor = MinorMatrixView[3, 4, drop_row=r, drop_col=c](matrix)
    for sample in range(-2, 7):
        var checksum = Int64(0)
        var start = perf_counter_ns()
        for i in range(65536):
            var index = black_box(i % (rows * cols))
            checksum += minor.read(index // cols, index % cols)
        var elapsed = perf_counter_ns() - start
        keep(checksum)
        if sample >= 0:
            print(r, c, sample, Float64(elapsed) / 65536, checksum, sep=",")


def main() raises:
    print("r,c,sample,ns,checksum")
    run[1, -1]()
    run[-1, 2]()
    run[1, 2]()
