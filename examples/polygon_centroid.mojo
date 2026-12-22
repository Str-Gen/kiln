from datastructures import IntPoint, polygon_centroid


def main() raises:
    comptime P = IntPoint
    var triangle: List[P] = [P(0, 0), P(4, 0), P(0, 5)]
    var c = polygon_centroid(triangle)
    print(c.x, c.y, "over", c.denominator)  # (4/3, 5/3)
