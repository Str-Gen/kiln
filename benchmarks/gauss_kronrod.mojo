"""One embedded panel and adaptive integration over a finite interval."""

from datastructures import QuadratureError
from integration_inputs import Shape, finite
from integration_timing import header, measure


def main() raises:
    header()
    comptime for n in [15, 21, 31]:
        for m in range(6):
            for sample in range(-2, 7):
                comptime for w in [0, 1, 2, 4, 8]:

                    def operation(i: Int) raises QuadratureError {m} -> Float64:
                        return finite[n, w](Shape(m % 3, i), m >= 3).value

                    measure(n, m, w, sample, 128 if m >= 3 else 640, operation)
