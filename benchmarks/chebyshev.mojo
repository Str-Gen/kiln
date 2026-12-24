"""Measure complete chebyshev batches by degree and input length."""

from std.benchmark import black_box
from datastructures import (
    SpecialFunctionError,
    ChebyshevSeries,
    chebyshev_t_many,
    chebyshev_u_many,
    chebyshev_t_prime_many,
)
from orthogonal_inputs import coordinate, degree
from spectral_inputs import coefficients
from gamma_timing import header, measure, points


def run(size: Int, g: Int) raises:
    var n = degree(g)
    var a = List[Float64](capacity=size)
    var series = ChebyshevSeries(coefficients(n))
    for i in range(size):
        a.append(coordinate(i, g))

    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def first_kind() raises SpecialFunctionError {
                        a, n
                    } -> Float64:
                        return points(chebyshev_t_many[w](n, black_box(a)))

                    measure(size, g, 0, w, sample, first_kind)

                    def second_kind() raises SpecialFunctionError {
                        a, n
                    } -> Float64:
                        return points(chebyshev_u_many[w](n, black_box(a)))

                    measure(size, g, 1, w, sample, second_kind)

                    def differentiate() raises SpecialFunctionError {
                        a, n
                    } -> Float64:
                        return points(
                            chebyshev_t_prime_many[w](n, black_box(a))
                        )

                    measure(size, g, 2, w, sample, differentiate)

                    def clenshaw() raises SpecialFunctionError {
                        a, n, series
                    } -> Float64:
                        return points(series.values[w](black_box(a)))

                    measure(size, g, 3, w, sample, clenshaw)


def main() raises:
    header()
    for size in [7, 67, 1027]:
        for g in [0, 2, 4, 6, 7]:
            run(size, g)
