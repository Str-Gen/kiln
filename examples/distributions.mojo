"""Evaluate complementary tails directly and keep the smaller probability."""

from datastructures import NormalDistribution


def main() raises:
    var standard = NormalDistribution()
    print(standard.cdf(0))  # 0.5
    print(standard.survival(9))  # Small and positive.
    var measured = NormalDistribution(mean=50, scale=5)
    print(measured.tails(55))  # Lower and upper probabilities at one sigma.
