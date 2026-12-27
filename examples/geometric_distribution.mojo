from datastructures import GeometricDistribution


def main() raises:
    var failures = GeometricDistribution(0.25)
    print(failures.survival(8))
    print(failures.inverse_survival(0.01))
