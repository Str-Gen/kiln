from datastructures import ExtremeValueDistribution


def main() raises:
    var maximum = ExtremeValueDistribution(25, 2)
    print(maximum.survival(35))
    print(maximum.inverse_survival(1e-8))
