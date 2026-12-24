"""Measure complete airy batches on real input grids."""

from std.benchmark import black_box
from datastructures import (
    SpecialFunctionError,
    airy_ai_many,
    airy_bi_many,
    airy_ai_prime_many,
    airy_bi_prime_many,
)
from wave_inputs import airy_domain
from gamma_timing import header, measure, points


def run(n: Int, g: Int) raises:
    var field = airy_domain(g)
    var a = List[Float64](capacity=n)
    for i in range(n):
        a.append(field.point(i, g))
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def airy_ai() raises SpecialFunctionError {a} -> Float64:
                        return points(airy_ai_many[w](black_box(a)))

                    measure(n, g, 0, w, sample, airy_ai)

                    def airy_bi() raises SpecialFunctionError {a} -> Float64:
                        return points(airy_bi_many[w](black_box(a)))

                    measure(n, g, 1, w, sample, airy_bi)

                    def airy_ai_prime() raises SpecialFunctionError {
                        a
                    } -> Float64:
                        return points(airy_ai_prime_many[w](black_box(a)))

                    measure(n, g, 2, w, sample, airy_ai_prime)

                    def airy_bi_prime() raises SpecialFunctionError {
                        a
                    } -> Float64:
                        return points(airy_bi_prime_many[w](black_box(a)))

                    measure(n, g, 3, w, sample, airy_bi_prime)


def main() raises:
    header()
    for n in [7, 67, 513]:
        for g in [0, 1, 2, 3, 4]:
            run(n, g)
