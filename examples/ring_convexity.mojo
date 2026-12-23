"""Distinguish a flat boundary vertex from an inward corner."""
from datastructures import IntPoint, ring_simplicity, ring_convexity


def main() raises:
    comptime P = IntPoint
    var path: List[P] = [P(0, 0), P(4, 0), P(4, 2), P(2, 2), P(0, 2)]
    for y in [2, 3, 1]:
        path[3].y = y
        if ring_simplicity(path).simple:
            var result = ring_convexity(path)
            print(y, result.convex, result.strict, result.counterclockwise)
