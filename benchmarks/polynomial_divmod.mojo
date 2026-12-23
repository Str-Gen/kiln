from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import Polynomial, PrimePolynomialField, polynomial_divmod


def run[n: Int, m: Int](mode: Int) raises:
    var a = Array[UInt64, n](fill=0)
    var b = Array[UInt64, m](fill=0)
    for i in range(n):
        a[i] = UInt64((17 + i * 3) % 101)
    for i in range(m):
        b[i] = UInt64((5 + i * 7) % 101)
    a[n - 1] = black_box(UInt64(1))
    b[m - 1] = black_box(UInt64(3))
    comptime P = Polynomial[PrimePolynomialField[101]]
    var p = P(Span(a))
    var q = P(Span(b))
    var count = max(1, 65536 // (n * m))
    for sample in range(-2, 7):
        var checksum = UInt64(0)
        var start = perf_counter_ns()
        for i in range(count):
            var division = polynomial_divmod(p, q)
            checksum += division[0].coefficient(i % (n - m + 1)) + division[
                1
            ].coefficient(i % m)
        keep(checksum)
        var elapsed = perf_counter_ns() - start
        if sample >= 0:
            print(
                mode,
                sample,
                Float64(elapsed) / Float64(count),
                checksum,
                sep=",",
            )


def main() raises:
    print("mode,sample,ns,checksum")
    run[8, 4](0)
    run[32, 16](1)
    run[64, 32](2)
