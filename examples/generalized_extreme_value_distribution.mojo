from datastructures import GeneralizedExtremeValueDistribution


def main() raises:
    var maximum = GeneralizedExtremeValueDistribution(25, 2, -0.25)
    print(maximum.quantile(1))
    print(maximum.survival(32))
