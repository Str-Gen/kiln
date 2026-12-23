"""Intersect prepared polygons and print their rational boundary."""
from datastructures import ConvexPolygon, IntPoint


def main() raises:
    comptime P = IntPoint
    var triangle = ConvexPolygon([P(-1, 0), P(4, 0), P(0, 3)])
    var window = ConvexPolygon([P(0, 1), P(2, 1), P(2, 4), P(0, 4)])
    for p in triangle.intersection(window):
        print(p.x, p.y, "over", p.denominator)
