"""Time packed symmetric and Hermitian operations including result disposal."""
from std.benchmark import keep
from std.complex import ComplexFloat64 as C
from datastructures import SymmetricMatrix, HermitianMatrix
from timing import header, measure


def _ops[
    upper: Bool, width: Int
](
    a: SymmetricMatrix[upper],
    x: List[Float64],
    label: StringSpan,
    rank: StringSpan,
    lanes: StringSpan,
):
    var n = len(x)
    var reps = max(2, 8192 // n // n)
    var b = a.copy()

    def apply(iteration: Int) {a, x, n} -> Int:
        try:
            var y = a.matvec[width](x)
            keep(y)
            return Int(y[n - 1])
        except:
            return -99999999

    def update(iteration: Int) {mut b, x, n} -> Int:
        try:
            b.rank_one_update[width](1, x)
            keep(b)
            var v = Int(b[n - 1, 0])
            b.rank_one_update[width](-1, x)
            keep(b)
            return v
        except:
            return -99999999

    measure(label, n, lanes, reps, apply)
    measure(rank, n, lanes, reps, update)


def _run[upper: Bool](n: Int, label: StringSpan, rank: StringSpan) raises:
    var a = SymmetricMatrix[upper](n)
    var h = HermitianMatrix[upper](n)
    var x = List[Float64](capacity=n)
    for i in range(n):
        x.append(Float64(43 * i % 113 - 56))
        for j in range(i + 1):
            var v = Float64((691 * i + 79 * j) % 997 - 498)
            a.set(i, j, v)
            h.set(i, j, C(v, Float64(i - j)))
    _ops[upper, 1](a, x, label, rank, "1")
    _ops[upper, 2](a, x, label, rank, "2")
    _ops[upper, 4](a, x, label, rank, "4")
    _ops[upper, 8](a, x, label, rank, "8")
    comptime if not upper:

        def build(iteration: Int) {n} -> Int:
            try:
                var b = SymmetricMatrix[False](n)
                for i in range(n):
                    for j in range(i + 1):
                        b.set(i, j, Float64((691 * i + 79 * j) % 997 - 498))
                keep(b)
                return Int(b[n - 1, n - 1])
            except:
                return -99999999

        def dense(iteration: Int) {n, h} -> Int:
            try:
                var z = h.to_dense()
                keep(z)
                return Int(z[n - 1].im)
            except:
                return -99999999

        measure("build", n, "1", max(2, 8192 // n // n), build)
        measure("hermitian", n, "1", max(2, 8192 // n // n), dense)


def main() raises:
    header()
    for n in [3, 17, 65, 257, 513]:
        _run[False](n, "lower", "add_lower")
        _run[True](n, "upper", "add_upper")
