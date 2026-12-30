"""Compare aligned and interleaved sparse supports at fixed work budgets."""

from std.benchmark import keep
from datastructures import SparseVector, SparseVectorEntry as Entry
from timing import header, measure


def _dot[
    width: Int, exact: Bool
](a: SparseVector, b: SparseVector, n: Int, label: StringSpan) raises:
    var expected = a.dot(b)
    if a.dot[width, exact=exact](b) != expected:
        raise Error("sparse dot mismatch")

    def product(rep: Int) {a, b} -> Int:
        try:
            var z = a.dot[width, exact=exact](b)
            keep(z)
            return Int(z)
        except:
            return -1

    measure(label, n, String(width), max(1, 65536 // n), product)


def _case(n: Int) raises:
    var left = List[Entry](capacity=n)
    var right = List[Entry](capacity=n)
    var mixed = List[Entry](capacity=n)
    var columns = List[Entry]()
    for i in range(n):
        var value = Float64(1 + i % 11)
        left.append(Entry(2 * i + 1, Float64(1 + i % 7)))
        right.append(Entry(2 * i + 1, value))
        mixed.append(Entry(2 * i + Int(i % 3 == 0), value))
    for j in range(7):
        columns.append(Entry(2 * j, Float64(j + 1)))
    var a = SparseVector(2 * n, left)
    var b = SparseVector(2 * n, right)
    var c = SparseVector(2 * n, mixed)
    var d = SparseVector(17, columns)

    def build(rep: Int) {left, n} -> Int:
        try:
            var x = SparseVector(2 * n, left)
            keep(x)
            return x.nnz() + Int(x.values()[n - 1])
        except:
            return -1

    def merge(rep: Int) {a, c} -> Int:
        try:
            var z = a.scaled_add(c, 2, 1)
            keep(z)
            return z.nnz() + Int(z.values()[0])
        except:
            return -1

    def outer(rep: Int) {a, d, n} -> Int:
        try:
            var z = a.outer(d)
            keep(z)
            return z.nnz() + Int(z[2 * n - 1, 12])
        except:
            return -1

    measure("build", n, "scalar", max(1, 16384 // n), build)
    measure("merge", n, "scalar", max(1, 16384 // n), merge)
    measure("outer", n, "scalar", max(1, 4096 // n), outer)
    comptime for w in [1, 2, 4, 8]:
        _dot[w, False](a, b, n, "aligned")
        _dot[w, False](a, c, n, "mixed")
        _dot[w, True](a, b, n, "aligned-exact")
        _dot[w, True](a, c, n, "mixed-exact")


def main() raises:
    header()
    for n in [7, 33, 257, 4099, 65537]:
        _case(n)
