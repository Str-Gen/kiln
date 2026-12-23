"""Evaluate 1 + 2x + 3x² + 4x³ once, then at a batch of points."""

from std.sys import simd_width_of
from datastructures import (
    FloatPolynomialRing,
    estrin_evaluate,
    estrin_evaluate_many,
)


def main() raises:
    var coefficients: Array[Float64, 4] = [1, 2, 3, 4]
    print(estrin_evaluate[FloatPolynomialRing](coefficients, 0.5))  # 3.25

    comptime width = simd_width_of[Float64]()
    var points: Array[Float64, 5] = [-1, -0.5, 0, 0.5, 1]
    var values = estrin_evaluate_many[width](coefficients, Span(points))
    for value in values:
        print(value)
