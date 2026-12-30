"""Measure an equatorial crossing of the dateline in Earth radii."""

from datastructures import Mercator, SphericalPoint


def main() raises:
    var map = Mercator(179)
    var p = map.forward(SphericalPoint(-179, 0))
    print("East in radii", p.x, "north", p.y)
