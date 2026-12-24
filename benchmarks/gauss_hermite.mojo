"""Integrate exponential, oscillating and rational factors under exp(-x*x)."""

from datastructures import QuadratureError
from integration_inputs import Shape, weighted
from integration_timing import header, measure


def main() raises:
    header()
    comptime for n in [7, 15, 32, 63]:
        for m in range(3, 6):
            for sample in range(-2, 7):
                comptime for w in [0, 1, 2, 4, 8]:

                    def operation(i: Int) raises QuadratureError {m} -> Float64:
                        return weighted[n, w](Shape(m, i))

                    measure(n, m, w, sample, 1024, operation)
