"""Count draws with a shared MT19937 stream, direct and mixture kernels."""
from datastructures import (
    BinomialSampler,
    NegativeBinomialSampler,
    GeometricSampler,
    PoissonSampler,
)
from sampler_timing import header, measure_count


def main() raises:
    header()
    for n in [7, 257, 4099]:
        measure_count(0, n, BinomialSampler(17, 0.125))
        measure_count(1, n, BinomialSampler(512, 0.375))
        measure_count(2, n, BinomialSampler(1000000, 0.99))
        measure_count(3, n, NegativeBinomialSampler(4, 0.35))
        measure_count(4, n, NegativeBinomialSampler(128, 0.625))
        measure_count(5, n, GeometricSampler(0.125))
        measure_count(6, n, GeometricSampler(0.5))
        measure_count(7, n, PoissonSampler(4))
        measure_count(8, n, PoissonSampler(10))
        measure_count(9, n, PoissonSampler(1000000))
