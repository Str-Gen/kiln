from std.math import inf
from datastructures import RealInterval, interval_atan


def main():
    var angles = interval_atan(RealInterval(1, inf[.float64]()))
    print("angle range in radians", angles.lower(), angles.upper())
