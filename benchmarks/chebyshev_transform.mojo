"""Measure sampling plus fitting, including FFT setup and coefficient storage."""

from std.benchmark import black_box, keep
from datastructures import (
    ChebyshevSeries,
    chebyshev_interpolate,
    chebyshev_approximate,
    SpecialFunctionError,
)
from gamma_timing import header, measure
from spectral_inputs import grid_size, SpectralFunction


def observed(series: ChebyshevSeries) -> Float64:
    keep(series)
    var c = series.coefficients()
    var total = Float64(len(c))
    if len(c):
        comptime for j in range(3):
            var i = 0 if j == 0 else len(c) // 2 if j == 1 else len(c) - 1
            total += abs(c[i]) + 0.25 * c[i]
    return total


def run(g: Int, mode: Int) raises:
    var n = grid_size(g)
    var f = SpectralFunction(mode)
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def fit() raises SpecialFunctionError {n, g, f} -> Float64:
                        if g == 8:
                            return observed(
                                chebyshev_approximate[w](
                                    black_box(f),
                                    tolerance=1e-12,
                                    max_refinements=4,
                                )
                            )
                        return observed(
                            chebyshev_interpolate[w](black_box(f), n)
                        )

                    measure(n, g, mode, w, sample, fit)


def main() raises:
    header()
    for g in [1, 3, 6, 7, 8]:
        for mode in [0, 2, 3, 5, 7]:
            run(g, mode)
