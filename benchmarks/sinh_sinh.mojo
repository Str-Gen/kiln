"""Whole-line integrals with Gaussian and algebraic tails."""

from datastructures import QuadratureError
from integration_inputs import Shape, whole
from integration_timing import header, measure


def main() raises:
    header()
    for m in range(6, 9):
        for sample in range(-2, 7):
            comptime for w in [0, 1, 2, 4, 8]:

                def operation(i: Int) raises QuadratureError {m} -> Float64:
                    return whole[w](Shape(m, i)).value

                measure(0, m, w, sample, 64, operation)
