from datastructures import RealInterval, interval_sinh


def main():
    var y = interval_sinh(RealInterval(-0.25, 1.0))
    print("sinh range", y.lower(), y.upper())
