"""Compare safeguarded first and second derivative proposals."""

from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import (
    RootBracket,
    RootStatus,
    HalleyStep,
    safeguarded_newton,
    safeguarded_root,
)


def _solve[order: Int](mode: Int, t: Float64) raises -> RootBracket:
    comptime if order == 1:
        if mode == 0:
            return safeguarded_newton(
                lambda (x: Float64) {imm t}: (x * x - t, 2 * x), 0, 4
            )
        if mode == 1:
            return safeguarded_newton(
                lambda (x: Float64) {imm t}: (
                    (x - t) * (1 + x * x),
                    1 + 3 * x * x - 2 * x * t,
                ),
                -1,
                10,
            )
        return safeguarded_newton(
            lambda (x: Float64) {imm t}: (x * x * x - t, 3 * x * x), 0, 4
        )
    else:
        if mode == 0:
            return safeguarded_root[HalleyStep](
                lambda (x: Float64) {imm t}: (x * x - t, 2 * x, Float64(2)),
                0,
                4,
            )
        if mode == 1:
            return safeguarded_root[HalleyStep](
                lambda (x: Float64) {imm t}: (
                    (x - t) * (1 + x * x),
                    1 + 3 * x * x - 2 * x * t,
                    6 * x - 2 * t,
                ),
                -1,
                10,
            )
        return safeguarded_root[HalleyStep](
            lambda (x: Float64) {imm t}: (x * x * x - t, 3 * x * x, 6 * x), 0, 4
        )


def main() raises:
    print("mode,variant,sample,ns,checksum,calls")
    for mode in range(3):
        for sample in range(-2, 7):
            comptime for order in [1, 2]:
                var checksum = Float64(0)
                var calls = 0
                var start = perf_counter_ns()
                for i in range(4096):
                    var result = _solve[order](
                        mode, black_box(Float64(i % 128 + 1) / 17)
                    )
                    if result.status != RootStatus.converged:
                        raise Error("unconverged derivative benchmark")
                    checksum += result.estimate()
                    calls += result.evaluations
                keep(checksum)
                keep(calls)
                var elapsed = perf_counter_ns() - start
                if sample >= 0:
                    print(
                        mode,
                        order,
                        sample,
                        Float64(elapsed) / 4096,
                        checksum,
                        calls,
                        sep=",",
                    )
