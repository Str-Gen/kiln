"""Separate recording into retained capacity from repeated reverse sweeps."""

from std.benchmark import black_box, keep
from std.time import perf_counter_ns
from datastructures import GradientTape


def _record[
    width: Int
](
    mut tape: GradientTape[width],
    a: SIMD[.float64, width],
    b: SIMD[.float64, width],
    rounds: Int,
) raises -> Int:
    tape.rewind(0)
    var x = tape.variable(a)
    var y = tape.variable(b)
    var z = x
    for _ in range(rounds):
        var p = tape.mul(z, y)
        var square = tape.mul(p, p)
        var add = tape.add(square, p)
        z = tape.add(add, y)
    return z


def _run[width: Int, reverse: Bool](rounds: Int, sample: Int) raises:
    var reps = max(64, 2048 // rounds)
    var tape = GradientTape[width]()
    var checksum = Float64(0)
    var elapsed = Int(0)
    for base in range(0, 8, width):
        var a = SIMD[.float64, width](0)
        var b = SIMD[.float64, width](0)
        for lane in range(width):
            a[lane] = 0.125 + Float64(base + lane) / 64
            b[lane] = 0.25 + Float64(base + lane) / 128
        var root = _record(tape, a, b, rounds)
        var total = SIMD[.float64, width](0)
        var start = perf_counter_ns()
        for _ in range(reps):
            comptime if reverse:
                var g = tape.gradient(black_box(root))
                keep(g)
                total += g[0] + g[1]
            else:
                root = _record(tape, black_box(a), b, rounds)
                keep(tape)
                total += tape.value(root)
        keep(total)
        elapsed += perf_counter_ns() - start
        checksum += total.reduce_add()
    if sample >= 0:
        print(
            rounds,
            Int(reverse),
            width,
            sample,
            Float64(elapsed) / Float64(8 * reps),
            checksum,
            8 * reps,
            sep=",",
        )


def main() raises:
    print("n,mode,width,sample,ns,checksum,work")
    for n in [1, 8, 32]:
        for sample in range(-2, 7):
            comptime for w in [1, 2, 4, 8]:
                _run[w, False](n, sample)
                _run[w, True](n, sample)
