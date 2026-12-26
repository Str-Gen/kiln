"""Measure the full cubic real-root operation, including the owned result."""

from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import cubic_roots


def _solve[width: Int](mode: Int, t: Float64) raises -> List[Float64]:
    if mode == 0:
        return cubic_roots[width](1, -1 - t, t - 12, 12 * t)
    if mode == 1:
        return cubic_roots[width](1, 0, 0, -t)
    return cubic_roots[width](1, 3, -t, -3 * t)


def main() raises:
    print("mode,variant,sample,ns,checksum,roots")
    for mode in range(3):
        for sample in range(-2, 7):
            comptime for width in [1, 2, 4]:
                var checksum = Float64(0)
                var count = 0
                var start = perf_counter_ns()
                for i in range(128):
                    var result = _solve[width](
                        mode, black_box(1 + Float64(i + 1) / 128)
                    )
                    count += len(result)
                    for j in range(len(result)):
                        checksum += Float64(j + 1) * result[j]
                keep(checksum)
                keep(count)
                var elapsed = perf_counter_ns() - start
                if sample >= 0:
                    print(
                        mode,
                        width,
                        sample,
                        Float64(elapsed) / 128,
                        checksum,
                        count,
                        sep=",",
                    )
