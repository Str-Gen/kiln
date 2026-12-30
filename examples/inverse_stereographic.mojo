"""Recover a geographic position from a polar chart."""

from datastructures import SphericalPoint, Stereographic, ProjectedPoint


def main() raises:
    var chart = Stereographic(SphericalPoint(0, 90))
    var p = chart.inverse(ProjectedPoint(1, -1))
    print("Longitude", p.longitude(), "latitude", p.latitude())
