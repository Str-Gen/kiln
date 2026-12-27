"""Subdivide long edges while retaining original vertices."""
from datastructures import IntPoint, densify_polyline


def main() raises:
    comptime P = IntPoint
    var path: List[P] = [P(0, 0), P(3, 4), P(6, 4)]
    for p in densify_polyline(path, 2.0, max_points=32):
        print(p.coords)
