"""Measure complete spherical harmonic batches by degree and input length."""

from std.benchmark import black_box, keep
from std.complex import ComplexFloat64
from datastructures import SpecialFunctionError, spherical_harmonic_many
from orthogonal_inputs import coordinate, degree
from spectral_inputs import polar, azimuth
from gamma_timing import header, measure


def complex_points(v: List[ComplexFloat64]) -> Float64:
    keep(v)
    var s = Float64(0)
    comptime for j in range(3):
        var i = 0 if j == 0 else len(v) // 2 if j == 1 else len(v) - 1
        var y = v[i]
        s += abs(y.re) + 0.25 * y.re + abs(y.im) + 0.25 * y.im
    return s


def run(size: Int, g: Int) raises:
    var n = degree(g)
    var a = List[Float64](capacity=size)
    var b = List[Float64](capacity=size)
    for i in range(size):
        a.append(polar(i, g))
        b.append(azimuth(i, g))
    for sample in range(-2, 7):
        for turn in range(4):
            comptime for j in range(4):
                if (turn + sample + 2) % 4 == j:
                    comptime w = 1 << j

                    def zonal() raises SpecialFunctionError {
                        a, n, b
                    } -> Float64:
                        return complex_points(
                            spherical_harmonic_many[w](
                                n, 0, black_box(a), black_box(b)
                            )
                        )

                    measure(size, g, 0, w, sample, zonal)

                    def positive() raises SpecialFunctionError {
                        a, n, b
                    } -> Float64:
                        return complex_points(
                            spherical_harmonic_many[w](
                                n, min(n, 3), black_box(a), black_box(b)
                            )
                        )

                    measure(size, g, 1, w, sample, positive)

                    def negative() raises SpecialFunctionError {
                        a, n, b
                    } -> Float64:
                        return complex_points(
                            spherical_harmonic_many[w](
                                n, -min(n, 3), black_box(a), black_box(b)
                            )
                        )

                    measure(size, g, 2, w, sample, negative)

                    def sectoral() raises SpecialFunctionError {
                        a, n, b
                    } -> Float64:
                        return complex_points(
                            spherical_harmonic_many[w](
                                n, n, black_box(a), black_box(b)
                            )
                        )

                    measure(size, g, 3, w, sample, sectoral)


def main() raises:
    header()
    for size in [7, 67, 1027]:
        for g in [0, 2, 4, 6, 7]:
            run(size, g)
