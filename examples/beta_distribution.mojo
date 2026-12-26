"""Find an equal-tail probability interval on the unit scale."""
from datastructures import BetaDistribution


def main() raises:
    var rate = BetaDistribution(8, 3)
    print(rate.pdf(0.6), rate.cdf(0.6), rate.survival(0.6))
    print(rate.quantile(0.025), rate.inverse_survival(0.025))
