from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import Polynomial, CheckedIntPolynomialRing


def run[n: Int](mode: Int) raises:
    var a = Array[Int64, n](fill=0)
    var b = Array[Int64, n](fill=0)
    for i in range(n):
        a[i] = Int64(i % 7 - 3)
        b[i] = Int64(i % 11 - 5)
    a[n - 1] = black_box(Int64(1))
    b[n - 1] = black_box(Int64(1))
    comptime P = Polynomial[CheckedIntPolynomialRing]
    var p = P(Span(a))
    var q = P(Span(b))
    var count = max(1, 65536 // (n * n))
    for sample in range(-2, 7):
        var checksum = Int64(0)
        var start = perf_counter_ns()
        for i in range(count):
            var product = p.multiply(q)
            checksum += product.coefficient(i % (2 * n - 1))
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
