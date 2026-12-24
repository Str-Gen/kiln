"""Produce a complete sparse product from prebuilt compressed rows."""

from std.benchmark import black_box, keep
from datastructures import csr_matmul
from array_inputs import left, right
from value_timing import header, measure


def run(n: Int, mode: Int) raises:
    var a = left(n)
    var b = right(n, mode)
    for sample in range(-2, 7):
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def multiply() raises {a, b} -> UInt64:
                        var c = csr_matmul[w](black_box(a), black_box(b))
                        keep(c)
                        var m = c.nnz()
                        var v = c.values()
                        return UInt64(m + c.column_indices()[m // 2]) + UInt64(
                            100000 + v[0] + 3 * v[m // 2] + 11 * v[m - 1]
                        )

                    measure(mode, n, w, sample, multiply)


def main() raises:
    header()
    for n in [7, 67, 257, 1027]:
        for mode in range(3):
            run(n, mode)
