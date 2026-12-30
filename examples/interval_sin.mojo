"""Bound the height of a rotating arm near its highest point."""

from datastructures import RealInterval, interval_sin
from std.math import pi


def main():
    var center = Float64(pi) / 2
    var angle = RealInterval(center - 0.1, center + 0.1)
    var height = RealInterval(3) * interval_sin(angle)
    print(height.lower(), height.upper())
    debug_assert(height.lower() > 2.98 and height.upper() == 3)
