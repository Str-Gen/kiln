from datastructures import HypergeometricDistribution


def main() raises:
    # Draw five from a population of twenty containing six marked items.
    var hits = HypergeometricDistribution(6, 5, 20)
    print(hits.pmf(2), hits.survival(1))
    print(hits.quantile(0.9))
