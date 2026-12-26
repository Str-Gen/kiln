"""Time brackets under each inverse interpolation width."""

from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import RootBracket, RootStatus, toms748_solve


def _solve[width: Int](mode: Int, t: Float64) raises -> RootBracket:
    if mode == 0:
        return toms748_solve[width](
            lambda (x: Float64) {imm t}: x * x - t, 0, 4
        )
    if mode == 1:
        return toms748_solve[width](
            lambda (x: Float64) {imm t}: (x - t) * (1 + x * x), -1, 10
        )
    return toms748_solve[width](
        lambda (x: Float64) {imm t}: x * x * x - t, 0, 4
    )


def main() raises:
    print("mode,variant,sample,ns,checksum,calls")
    for mode in range(3):
        for sample in range(-2, 7):
            comptime for width in [1, 2, 4]:
                var checksum = Float64(0)
                var calls = 0
                var start = perf_counter_ns()
                for i in range(4096):
                    var result = _solve[width](
                        mode, black_box(Float64(i % 128 + 1) / 17)
                    )
                    if result.status != RootStatus.converged:
                        raise Error("unconverged TOMS 748 benchmark")
                    checksum += result.estimate()
                    calls += result.evaluations
                keep(checksum)
                keep(calls)
                var elapsed = perf_counter_ns() - start
                if sample >= 0:
                    print(
                        mode,
                        width,
                        sample,
                        Float64(elapsed) / 4096,
                        checksum,
                        calls,
                        sep=",",
                    )
