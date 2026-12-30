"""Horizontal reach of a cable over a bounded range of angles."""

from datastructures import RealInterval, interval_cos


def main():
    var length = RealInterval(7.5, 8)
    var angle = RealInterval(-0.2, 0.3)
    var reach = length * interval_cos(angle)
    print(reach.lower(), reach.upper())
    debug_assert(reach.lower() > 7.1 and reach.upper() == 8)
