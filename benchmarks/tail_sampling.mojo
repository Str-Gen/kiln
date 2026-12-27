"""Seeded Student, Weibull, inverse Gaussian and type I maximum draws."""
from datastructures import (
    StudentsTSampler,
    WeibullSampler,
    InverseGaussianSampler,
    ExtremeValueSampler,
)
from sampler_timing import header, measure_real


def main() raises:
    header()
    for n in [7, 257, 4099]:
        measure_real(0, n, StudentsTSampler(0.125))
        measure_real(1, n, StudentsTSampler(1))
        measure_real(2, n, StudentsTSampler(8))
        measure_real(3, n, WeibullSampler(0.5, 2))
        measure_real(4, n, WeibullSampler(2, 3))
        measure_real(5, n, WeibullSampler(3, 4))
        measure_real(6, n, InverseGaussianSampler(1, 2))
        measure_real(7, n, InverseGaussianSampler(10, 1))
        measure_real(8, n, ExtremeValueSampler(0, 1))
        measure_real(9, n, ExtremeValueSampler(500, 40))
