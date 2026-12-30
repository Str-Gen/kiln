"""Distances on a sphere, with a route across the dateline."""

from datastructures import SphericalPoint


def main() raises:
    var start = SphericalPoint(179, 0)
    var stops: List[SphericalPoint] = [
        start,
        SphericalPoint(-179, 0),
        SphericalPoint(0, 90),
        SphericalPoint(-1, 0),
    ]
    var km = start.distances[4](stops, 6371)
    for i in range(len(km)):
        print(stops[i].longitude(), stops[i].latitude(), km[i], "km")
