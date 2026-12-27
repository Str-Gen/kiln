"""Time a transposed band product and nine packed triangular right-hand sides."""
from std.benchmark import keep
from datastructures import BandedMatrix, TriangularMatrix
from timing import header, measure


def _case[w: Int](n: Int) raises:
    var a = BandedMatrix(n, n, 7, 5)
    var t = TriangularMatrix[False, False](n)
    for i in range(n):
        for j in range(max(0, i - 7), min(n, i + 6)):
            a.set(i, j, Float64(i - j))
        t.set(i, i, 1)
        if i:
            t.set(i, i - 1, -0.5)
    var x = List[Float64](length=n, fill=1)
    var b = List[Float64](length=9 * n, fill=1)

    def product(rep: Int) {a, x, n} -> Int:
        try:
            var v = a.transpose_matvec[w](x)
            keep(v)
            return Int(v[0] + v[n - 1])
        except:
            return -9999999

    def solve(rep: Int) {t, b, n} -> Int:
        try:
            var v = t.solve_many[w](b, 9)
            keep(v)
            return Int(v[n * 9 - 1] * 1e6)
        except:
            return -9999999

    measure("product", n, String(w), max(1, 4096 // n), product)
    measure("solve", n, String(w), max(1, 8192 // (n * n)), solve)


def main() raises:
    header()
    for n in [13, 33, 65, 129, 257]:
        comptime for w in [1, 2, 4, 8]:
            _case[w](n)
