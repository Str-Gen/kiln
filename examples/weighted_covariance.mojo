from datastructures import WeightedPairedStats


def main() raises:
    var s = WeightedPairedStats()
    s.update(1, 6, 2)
    s.update(3, 2, 1)
    s.update(2, 4, 0.5)
    print(s.population_covariance(), s.correlation())
