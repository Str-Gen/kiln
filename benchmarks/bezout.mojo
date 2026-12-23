from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import extended_gcd


def main():
    print("n,sample,ns,checksum")
    for n in [64, 4096, 65536]:
        var state = UInt64(20261223)
        var a = List[Int64](capacity=n)
        var b = List[Int64](capacity=n)
        for _ in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            a.append(Int64((state >> 32) % 65535 + 1))
            state = state * 6364136223846793005 + 1442695040888963407
            b.append(Int64((state >> 32) % 65535 + 1))
        for sample in range(-2, 7):
            var checksum = Int64(0)
            var start = perf_counter_ns()
            for _ in range(65536 // n):
                for i in range(n):
                    var r = extended_gcd(black_box(a[i]), black_box(b[i]))
                    checksum += Int64(r.gcd) + Int64(r.x) + Int64(r.y)
            var elapsed = perf_counter_ns() - start
            keep(checksum)
            if sample >= 0:
                print(n, sample, Float64(elapsed) / 65536, checksum, sep=",")
