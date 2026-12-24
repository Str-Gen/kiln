"""Many right-hand sides from padded, stepped and transposed dense rows."""

from std.benchmark import black_box, keep
from datastructures import csr_dense, csr_matvec
from array_inputs import left, dense_data, rhs
from value_timing import header, measure


def score(c: List[Float64]) -> UInt64:
    keep(c)
    var m = len(c)
    return UInt64(m) + UInt64(100000 + c[0] + 3 * c[m // 2] + 11 * c[m - 1])


def run(n: Int, mode: Int) raises:
    var a = left(n)
    var data = dense_data(n, mode)
    var b = rhs(data, n, mode)
    for sample in range(-2, 7):

        def columns() raises {a, b, n} -> UInt64:
            var c = List[Float64](length=a.rows() * n, fill=0)
            var v = List[Float64](length=a.cols(), fill=0)
            for j in range(n):
                for i in range(len(v)):
                    v[i] = b[i, j]
                var y = csr_matvec(black_box(a), v)
                for i in range(len(y)):
                    c[i * n + j] = y[i]
            return score(c)

        measure(mode, n, 0, sample, columns)
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def multiply() raises {a, b} -> UInt64:
                        var c = csr_dense[w](black_box(a), black_box(b))
                        return score(c)

                    measure(mode, n, w, sample, multiply)


def main() raises:
    header()
    for n in [7, 67, 257, 1027]:
        for mode in range(3):
            run(n, mode)
