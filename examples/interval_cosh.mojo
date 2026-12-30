from datastructures import RealInterval, interval_cosh


def main():
    var y = interval_cosh(RealInterval(-2.0, 1.0))
    print("minimum", y.lower(), "upper bound", y.upper())
