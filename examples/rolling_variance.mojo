"""Keep a trailing three-row window for two sensors."""

from datastructures import RollingVariance


def main() raises:
    var window = RollingVariance[2](3)
    for i in range(5):
        window.push(SIMD[.float64, 2](Float64(i), Float64(2 * i)))
    print(window.mean(), window.sample_variance())
    window.evict()
    print(len(window), window.population_variance())
