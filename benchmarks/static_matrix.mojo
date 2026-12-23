from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import StaticMatrixView, MatrixView


def run[r: Int, c: Int, rs: Int, cs: Int, off: Int]() raises:
    var data = Array[Int64, 32](fill_with=lambda i: Int64(i - 3))
    var fixed = StaticMatrixView[
        r, c, row_stride=rs, col_stride=cs, offset=off
    ](data)
    var dynamic = MatrixView(
        Span(data), r, c, row_stride=rs, col_stride=cs, offset=off
    )
    for variant in range(2):
        for sample in range(-2, 7):
            var checksum = Int64(0)
            var start = perf_counter_ns()
            for i in range(65536):
                var index = black_box(i % (r * c))
                if variant == 0:
                    checksum += fixed.read(index // c, index % c)
                else:
                    checksum += dynamic[index // c, index % c]
            var elapsed = perf_counter_ns() - start
            keep(checksum)
            if sample >= 0:
                print(
                    r,
                    c,
                    rs,
                    cs,
                    off,
                    variant,
                    sample,
                    Float64(elapsed) / 65536,
                    checksum,
                    sep=",",
                )


def main() raises:
    print("rows,cols,rs,cs,offset,variant,sample,ns,checksum")
    run[3, 4, 5, 1, 1]()
    run[3, 4, 1, 5, 1]()
    run[2, 3, -5, 2, 10]()
    run[3, 2, 2, -7, 8]()
