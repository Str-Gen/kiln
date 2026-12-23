from std.benchmark import black_box, keep
from std.bit import log2_floor
from std.time import perf_counter_ns
from datastructures import checked_integer_log2


def main() raises:
    print("n,variant,sample,ns,checksum")
    for n in [64, 4096, 65536]:
        var state = UInt64(20261223)
        var values = List[UInt64](capacity=n)
        for _ in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            values.append(state | 1)
        for mode in range(2):
            for sample in range(-2, 7):
                var checksum = 0
                var start = perf_counter_ns()
                for _ in range(65536 // n):
                    for i in range(n):
                        var x = black_box(values[i])
                        if mode == 0:
                            checksum += checked_integer_log2(x)
                        else:
                            checksum += Int(log2_floor(x))
                var elapsed = perf_counter_ns() - start
                keep(checksum)
                if sample >= 0:
                    print(
                        n,
                        mode,
                        sample,
                        Float64(elapsed) / 65536,
                        checksum,
                        sep=",",
                    )
