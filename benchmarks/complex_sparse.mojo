"""Time sorted complex CSR assembly, vector products and sparse multiplication."""
from std.benchmark import keep
from std.complex import ComplexFloat64 as C
from datastructures import ComplexSparseEntry as E, ComplexCSRMatrix
from timing import header, measure


def _forward[w: Int](a: ComplexCSRMatrix, x: List[C], n: Int):
    def forward(rep: Int) {a, x, n} -> Int:
        try:
            var y = a.matvec[w](x)
            keep(y)
            return Int(y[0].re + y[n - 1].im)
        except:
            return -9999999

    measure("forward", n, String(w), max(1, 8192 // n), forward)


def _case(n: Int) raises:
    var entries = List[E]()
    var second = List[E]()
    var x = List[C](length=n, fill=C(2, 1))
    for i in range(n):
        for j in range(max(0, i - 8), i + 1):
            entries.append(E(i, j, C(Float64(i - j + 1), 2)))
        if i:
            second.append(E(i, i - 1, C(3, -1)))
        second.append(E(i, i, C(1, 1)))
    var a = ComplexCSRMatrix(n, n, entries)
    var b = ComplexCSRMatrix(n, n, second)

    def build(rep: Int) {entries, n} -> Int:
        try:
            var z = ComplexCSRMatrix(n, n, entries)
            keep(z)
            return z.nnz()
        except:
            return -9999999

    def adjoint(rep: Int) {a, x, n} -> Int:
        try:
            var y = a.adjoint_matvec(x)
            keep(y)
            return Int(y[0].re + y[n - 1].im)
        except:
            return -9999999

    def multiply(rep: Int) {a, b, n} -> Int:
        try:
            var z = a.matmul(b)
            keep(z)
            return z.nnz() + Int(z[n - 1, n - 1].im)
        except:
            return -9999999

    measure("build", n, "scalar", max(1, 1024 // n), build)
    comptime for w in [1, 2, 4, 8]:
        _forward[w](a, x, n)
    measure("adjoint", n, "scalar", max(1, 8192 // n), adjoint)
    measure("multiply", n, "scalar", max(1, 128 // n), multiply)


def main() raises:
    header()
    for n in [9, 33, 129, 513, 4099]:
        _case(n)
