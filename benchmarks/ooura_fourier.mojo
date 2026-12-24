"""Measure plan construction and separate oscillatory frequency sweeps."""

from std.benchmark import black_box, keep
from datastructures import OouraFourier, QuadratureError
from integration_inputs import Shape, fourier
from integration_timing import header, measure


def main() raises:
    header()
    comptime for cosine in [False, True]:
        var plan = OouraFourier[cosine](8)
        for sample in range(-2, 7):

            def setup(i: Int) raises QuadratureError -> Float64:
                var a = OouraFourier[cosine](black_box(8))
                keep(a)
                return Float64(len(a))

            measure(Int(cosine), -1, 0, sample, 4, setup)
        for m in range(9, 13):
            if (m == 11 and cosine) or (m == 12 and not cosine):
                continue
            for sample in range(-2, 7):
                comptime for w in [0, 1, 2, 4, 8]:

                    def operation(
                        i: Int,
                    ) raises QuadratureError {plan, m} -> Float64:
                        return fourier[cosine, w](plan, Shape(m, i)).value

                    measure(Int(cosine), m, w, sample, 64, operation)
