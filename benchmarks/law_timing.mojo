"""Time scalar and vector queries on an existing, checked distribution."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import ContinuousDistribution, DistributionError
from gamma_timing import points
from law_inputs import LawInputs


def _tails_score(xs: List[Tuple[Float64, Float64]]) -> Float64:
    keep(xs)
    var s = Float64(0)
    for i in [0, len(xs) // 2, len(xs) - 1]:
        s += xs[i][0] + 3 * xs[i][1]
    return s


def _time[
    width: Int
](
    law: Some[ContinuousDistribution], d: LawInputs, op: Int, sample: Int
) raises DistributionError:
    var xs = ImmSpan(d.x)[1:]
    var ps = ImmSpan(d.p)[1:]
    var n = len(xs)
    var reps = max(2, 512 // n)
    var checksum = Float64(0)
    var start = perf_counter_ns()
    for _ in range(reps):
        var value: Float64
        match op:
            case 0:
                value = points(black_box(law).pdf_many[width](black_box(xs)))
            case 1:
                value = _tails_score(
                    black_box(law).tails_many[width](black_box(xs))
                )
            case 2:
                value = points(
                    black_box(law).quantile_many[width](black_box(ps))
                )
            case _:
                value = points(
                    black_box(law).quantile_many[width, True](black_box(ps))
                )
        keep(value)
        checksum += value
    var elapsed = perf_counter_ns() - start
    keep(checksum)
    if sample >= 0:
        print(
            n,
            d.group,
            4 * d.family + op,
            width,
            sample,
            reps,
            Float64(elapsed) / Float64(reps),
            checksum,
            sep=",",
        )


def measure_law(
    law: Some[ContinuousDistribution], d: LawInputs
) raises DistributionError:
    for op in range(4):
        for sample in range(-2, 7):
            for turn in range(4):
                comptime for j in range(4):
                    if (turn + sample + 2) % 4 == j:
                        _time[1 << j](law, d, op, sample)
