"""Seeded gamma, proportion, squared normal and variance ratio draws."""
from datastructures import (
    GammaSampler,
    BetaSampler,
    ChiSquaredSampler,
    FisherFSampler,
)
from sampler_timing import header, measure_real


def main() raises:
    header()
    for n in [7, 257, 4099]:
        measure_real(0, n, GammaSampler(0.5, 2))
        measure_real(1, n, GammaSampler(1, 1))
        measure_real(2, n, GammaSampler(50, 1))
        measure_real(3, n, BetaSampler(0.25, 0.5))
        measure_real(4, n, BetaSampler(3, 10))
        measure_real(5, n, ChiSquaredSampler(1))
        measure_real(6, n, ChiSquaredSampler(8))
        measure_real(7, n, ChiSquaredSampler(49.5))
        measure_real(8, n, FisherFSampler(1, 24))
        measure_real(9, n, FisherFSampler(17, 35))
