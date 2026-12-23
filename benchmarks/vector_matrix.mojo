from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import (
    FixedVectorView,
    ArrayMatrixView,
    matrix_vector_product,
    vector_matrix_product,
)


def main() raises:
    print("n,variant,sample,ns,checksum")
    for n in [64, 4096, 65536]:
        var matrices = List[Array[Array[Int64, 3], 2]](capacity=n)
        var rows = List[Array[Int64, 2]](capacity=n)
        var cols = List[Array[Int64, 3]](capacity=n)
        for seed in range(n):
            var m = Array[Array[Int64, 3], 2](fill=Array[Int64, 3](fill=0))
            var row = Array[Int64, 2](fill=0)
            var col = Array[Int64, 3](fill=0)
            for i in range(2):
                for j in range(3):
                    m[i][j] = Int64(3 * i - j + seed % 5)
            for i in range(2):
                row[i] = Int64(i * 3 - seed)
            for j in range(3):
                col[j] = Int64(seed - j * 7)
            matrices.append(m^)
            rows.append(row^)
            cols.append(col^)
        for variant in range(2):
            for sample in range(-2, 7):
                var checksum = Int64(0)
                var start = perf_counter_ns()
                for i in range(65536):
                    var index = black_box(i % n)
                    var m = ArrayMatrixView(matrices[index])
                    if variant == 0:
                        var r = matrix_vector_product(
                            m, FixedVectorView(cols[index])
                        )
                        checksum += Int64(r[0]) + Int64(r[1])
                    else:
                        var r = vector_matrix_product(
                            FixedVectorView(rows[index]), m
                        )
                        checksum += Int64(r[0]) + Int64(r[1]) + Int64(r[2])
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
