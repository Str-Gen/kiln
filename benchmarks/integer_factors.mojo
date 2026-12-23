from std.benchmark import black_box, keep
from std.math import gcd, lcm
from std.time import perf_counter_ns
from datastructures import gcd_magnitude, checked_lcm


def main() raises:
    print("workload,n,variant,sample,ns,checksum")
    for n in [64, 4096, 65536]:
        for mode in range(2):
            var state = UInt64(20261223)
            var a = List[Int64](capacity=n)
            var b = List[Int64](capacity=n)
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var x = Int64(state >> UInt64(32 if mode == 0 else 1))
                state = state * 6364136223846793005 + 1442695040888963407
                var y = Int64(state >> UInt64(32 if mode == 0 else 1))
                if mode == 0:
                    x %= 65536
                    y %= 65536
                a.append(-x if i % 2 else x)
                b.append(-y if i % 3 else y)
            for variant in range(4 if mode == 0 else 1):
                for sample in range(-2, 7):
                    var checksum = UInt64(0)
                    var start = perf_counter_ns()
                    for _ in range(65536 // n):
                        for i in range(n):
                            var x = black_box(a[i])
                            var y = black_box(b[i])
                            if variant == 0:
                                checksum += gcd_magnitude(x, y)
                            elif variant == 1:
                                checksum += UInt64(gcd(Int(x), Int(y)))
                            elif variant == 2:
                                checksum += checked_lcm(x, y)
                            else:
                                checksum += UInt64(lcm(Int(x), Int(y)))
                    var elapsed = perf_counter_ns() - start
                    keep(checksum)
                    if sample >= 0:
                        print(
                            mode,
                            n,
                            variant,
                            sample,
                            Float64(elapsed) / 65536,
                            checksum,
                            sep=",",
                        )
