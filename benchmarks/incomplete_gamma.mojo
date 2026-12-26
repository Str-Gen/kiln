"""Time complete gamma batches on the comparison inputs."""

from std.benchmark import black_box, keep
from datastructures import (
    SpecialFunctionError,
    gamma_tails_many,
    gamma_inverse_many,
    ProbabilityTails,
)
from probability_inputs import gamma_point, probability
from gamma_timing import header, measure, points


def pair_score(v: List[ProbabilityTails]) -> Float64:
    keep(v)
    var s = Float64(0)
    comptime for j in range(3):
        var i = 0 if j == 0 else len(v) // 2 if j == 1 else len(v) - 1
        s += v[i].lower + 3 * v[i].upper
    return s


def run(n: Int, index: Int) raises:
    var a = List[Float64](capacity=n)
    var x = List[Float64](capacity=n)
    var p = List[Float64](capacity=n)
    for i in range(n):
        var (a0, x0) = gamma_point(i % 1027, index)
        a.append(a0)
        x.append(x0)
        p.append(probability(i % 1027, index))
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def both() raises SpecialFunctionError {a, x} -> Float64:
                        return pair_score(
                            gamma_tails_many[w](black_box(a), black_box(x))
                        )

                    measure(n, index, 0, w, sample, both)

                    def lower() raises SpecialFunctionError {a, p} -> Float64:
                        return points(
                            gamma_inverse_many[w](black_box(a), black_box(p))
                        )

                    measure(n, index, 1, w, sample, lower)

                    def upper() raises SpecialFunctionError {a, p} -> Float64:
                        return points(
                            gamma_inverse_many[w, True](
                                black_box(a), black_box(p)
                            )
                        )

                    measure(n, index, 2, w, sample, upper)


def main() raises:
    header()
    for n in [7, 67, 1027]:
        for index in [0, 1, 2, 3, 6]:
            run(n, index)
