"""Time cardinal trigonometric construction, individual and grouped queries."""
from std.benchmark import black_box, keep
from datastructures import CardinalTrigonometric, InterpolationError
from curve_inputs import signal
from curve_timing import measure, score, total, signal_queries


def main() raises:
    print("n,mode,width,sample,ns,checksum,work")
    for n in [7, 64, 257, 1024]:
        var data = signal(n, 0)
        var wave = CardinalTrigonometric(data, -3.5, 0.25)
        var times = signal_queries(n)
        var reps = max(2, 65536 // (n * 257))
        for sample in range(-2, 7):
            comptime for w in [1, 2, 4, 8]:

                def build() raises InterpolationError {data} -> Float64:
                    var f = CardinalTrigonometric[w](
                        black_box(data), -3.5, 0.25
                    )
                    keep(f)
                    return Float64(len(f)) + f.period()

                measure(n, 0, w, sample, max(2, 4096 // n), build)
            comptime for mode in [1, 2, 3]:

                def direct() raises InterpolationError {wave, times} -> Float64:
                    var acc = Float64(0)
                    for t in black_box(times):
                        comptime if mode == 1:
                            acc += score(wave.value(t))
                        else:
                            acc += score(wave.derivative[mode - 1](t))
                    return acc

                measure(n, mode, 0, sample, reps, direct)
                comptime for w in [1, 2, 4, 8]:

                    def batch() raises InterpolationError {
                        wave, times
                    } -> Float64:
                        comptime if mode == 1:
                            return total(wave.values[w](black_box(times)))
                        else:
                            return total(
                                wave.derivatives[mode - 1, w](black_box(times))
                            )

                    measure(n, mode, w, sample, reps, batch)
