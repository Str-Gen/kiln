from datastructures import ParetoDistribution


def main() raises:
    var cost = ParetoDistribution(100, 2)
    print(cost.survival(500))
    print(cost.inverse_survival(0.01))
