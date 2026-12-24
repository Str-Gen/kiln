"""Estimate the 90th percentile independently for two sensors."""

from datastructures import PSquareQuantile


def main() raises:
    var q = PSquareQuantile[2](0.9)
    for i in range(1000):
        q.update(SIMD[.float64, 2](Float64(i % 37), Float64(i % 83)))
    print(q.count(), q.estimate())
