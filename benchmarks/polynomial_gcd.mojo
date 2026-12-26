from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import Polynomial, PrimePolynomialField, polynomial_gcd


def run[n: Int](mode: Int) raises:
    var a = Array[UInt64, n](fill=0)
    for i in range(n):
        a[i] = UInt64((17 + i * 3) % 101)
    a[n - 1] = black_box(UInt64(1))
    var b: Array[UInt64, 2] = [1, 1]
    var c: Array[UInt64, 2] = [2, 1]
    comptime P = Polynomial[PrimePolynomialField[101]]
    var factor = P(Span(a))
    var p = factor.multiply(P(Span(b)))
    var q = factor.multiply(P(Span(c)))
    var count = max(1, 65536 // (n * n))
    for sample in range(-2, 7):
        var checksum = UInt64(0)
        var start = perf_counter_ns()
        for i in range(count):
            var gcd = polynomial_gcd(p, q)
            checksum += gcd.coefficient(i % n)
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
    run[4](0)
    run[16](1)
    run[64](2)
