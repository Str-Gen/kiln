"""Measure complete bessel_prime batches on real input grids."""

from std.benchmark import black_box
from datastructures import (
    SpecialFunctionError,
    cyl_bessel_j_prime_many,
    cyl_neumann_prime_many,
    cyl_bessel_i_prime_many,
    cyl_bessel_k_prime_many,
)
from wave_inputs import cylinder_domain
from gamma_timing import header, measure, points


def run(n: Int, g: Int) raises:
    var field = cylinder_domain(g)
    var v = field.order
    var a = List[Float64](capacity=n)
    for i in range(n):
        a.append(field.point(i, g))
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def cyl_bessel_j_prime() raises SpecialFunctionError {
                        a, v
                    } -> Float64:
                        return points(
                            cyl_bessel_j_prime_many[w](v, black_box(a))
                        )

                    measure(n, g, 0, w, sample, cyl_bessel_j_prime)

                    def cyl_neumann_prime() raises SpecialFunctionError {
                        a, v
                    } -> Float64:
                        return points(
                            cyl_neumann_prime_many[w](v, black_box(a))
                        )

                    measure(n, g, 1, w, sample, cyl_neumann_prime)

                    def cyl_bessel_i_prime() raises SpecialFunctionError {
                        a, v
                    } -> Float64:
                        return points(
                            cyl_bessel_i_prime_many[w](v, black_box(a))
                        )

                    measure(n, g, 2, w, sample, cyl_bessel_i_prime)

                    def cyl_bessel_k_prime() raises SpecialFunctionError {
                        a, v
                    } -> Float64:
                        return points(
                            cyl_bessel_k_prime_many[w](v, black_box(a))
                        )

                    measure(n, g, 3, w, sample, cyl_bessel_k_prime)


def main() raises:
    header()
    for n in [7, 67, 513]:
        for g in [0, 1, 2, 4, 7]:
            run(n, g)
