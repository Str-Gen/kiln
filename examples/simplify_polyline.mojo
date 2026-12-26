"""Keep source indices to align a reduced path with associated timestamps."""
from datastructures import IntPoint, simplify_polyline


def main() raises:
    comptime P = IntPoint
    var path: List[P] = [P(0, 0), P(2, 1), P(4, 0), P(5, 5), P(8, 5)]
    var times: List[Int] = [0, 10, 20, 30, 40]
    for i in simplify_polyline(path, 1.0):
        print(times[i], path[i].x, path[i].y)
