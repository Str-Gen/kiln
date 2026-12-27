"""Evaluate the time fraction above a threshold on an oscillation."""
from datastructures import ArcsineDistribution


def main() raises:
    var height = ArcsineDistribution(-1, 1)
    print(height.pdf(0.25), height.cdf(0.25), height.survival(0.25))
    print(height.quantile(0.25), height.inverse_survival(0.25))
