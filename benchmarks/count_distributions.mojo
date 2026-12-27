"""Masses, probability pairs and integer inverses of count laws."""
from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import (
    CountDistribution,
    DistributionError,
    BernoulliDistribution,
    GeometricDistribution,
    NegativeBinomialDistribution,
    HypergeometricDistribution,
)
from gamma_timing import points, header
from law_timing import _tails_score
from count_inputs import CountInputs


def _integer_score(xs: List[Int]) -> Float64:
    keep(xs)
    var s = Float64(0)
    for i in [0, len(xs) // 2, len(xs) - 1]:
        s += 1.25 * Float64(xs[i])
    return s


def _time[
    width: Int
](
    law: Some[CountDistribution], d: CountInputs, op: Int, sample: Int
) raises DistributionError:
    var xs = ImmSpan(d.k)[1:]
    var ps = ImmSpan(d.p)[1:]
    var n = len(xs)
    var reps = max(2, 512 // n)
    var checksum = Float64(0)
    var start = perf_counter_ns()
    for _ in range(reps):
        var value: Float64
        match op:
            case 0:
                value = points(black_box(law).pmf_many[width](black_box(xs)))
            case 1:
                value = _tails_score(
                    black_box(law).tails_many[width](black_box(xs))
                )
            case 2:
                value = _integer_score(
                    black_box(law).quantile_many[width](black_box(ps))
                )
            case _:
                value = _integer_score(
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


def _measure(
    law: Some[CountDistribution], d: CountInputs
) raises DistributionError:
    for op in range(4):
        for sample in range(-2, 7):
            for turn in range(4):
                comptime for j in range(4):
                    if (turn + sample + 2) % 4 == j:
                        _time[1 << j](law, d, op, sample)


def main() raises:
    header()
    for n in [13, 67, 1027]:
        for m in range(4):
            for g in [0, 1, 3, 7]:
                var d = CountInputs(m, g, n)
                match m:
                    case 0:
                        _measure(BernoulliDistribution(d.a), d)
                    case 1:
                        _measure(GeometricDistribution(d.a), d)
                    case 2:
                        _measure(NegativeBinomialDistribution(d.a, d.b), d)
                    case _:
                        _measure(
                            HypergeometricDistribution(
                                Int(d.a), Int(d.b), Int(d.c)
                            ),
                            d,
                        )
