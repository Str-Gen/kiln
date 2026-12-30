"""Project a station onto a polar chart."""

from datastructures import SphericalPoint, Stereographic


def main() raises:
    var polar = Stereographic(SphericalPoint(0, 90))
    var xy = polar.forward(SphericalPoint(-21.94, 64.15))
    print("Station", xy.x, xy.y)
