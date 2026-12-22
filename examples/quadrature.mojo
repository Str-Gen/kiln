"""Integrate supplied samples, preserving their order and orientation."""

from std.math import exp, sqrt
from datastructures import (
    exp_sinh,
    tanh_sinh,
    tanh_sinh_distances,
    QuadratureStatus,
    gauss_legendre,
    composite_trapezoid,
)


def main() raises:
    var time: List[Float64] = [0, 0.25, 1, 3]
    var speed: List[Float64] = [0, 1, 4, 12]
    print(composite_trapezoid(time, speed))  # 18, the distance under speed=4t.
    # A two-point Gauss rule integrates cubics exactly in real arithmetic.
    print(gauss_legendre[2](lambda x: x * x * x, 0, 2))  # Approximately 4.
    # Compute the beta integral with both endpoint distances intact.
    var area = tanh_sinh_distances(lambda l, r: 1 / (sqrt(l) * sqrt(r)), 0, 1)
    if area.status == QuadratureStatus.converged:
        print(area.value)  # Approximately pi.
    var limited = tanh_sinh(lambda x: 1 / sqrt(x), 0, 1, max_evaluations=8)
    print(limited.status, limited.evaluations)
    var tail = exp_sinh(lambda x: exp(-x), max_evaluations=2048)
    if tail.status == QuadratureStatus.converged:
        print(tail.value, tail.evaluations)  # Integral from zero to infinity.
    print(
        exp_sinh(lambda x: 1 / x, 1).status
    )  # Harmonic tail does not decay fast enough.
    # Resolve a narrow density by supplying its characteristic scale.
    var s = Float64(1e-200)

    def density(x: Float64) {s} -> Float64:
        return exp(-x / s) / s

    var result = exp_sinh(density)
    if result.status == QuadratureStatus.sampled_zero:
        result = exp_sinh(density, scale=s)
    print(result.status, result.value)
