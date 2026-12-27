"""Find a planning threshold from a minimum, mode and maximum."""
from datastructures import TriangularDistribution


def main() raises:
    var days = TriangularDistribution(1, 2, 8)
    print(days.pdf(2), days.cdf(2), days.survival(2))
    print(days.quantile(0.9), days.inverse_survival(1e-5))
