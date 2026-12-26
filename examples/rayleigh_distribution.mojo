from datastructures import RayleighDistribution


def main() raises:
    var distance = RayleighDistribution(3)
    print(distance.cdf(2))
    print(distance.quantile(0.95))
