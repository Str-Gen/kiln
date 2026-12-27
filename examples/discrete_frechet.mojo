"""Reversing the traversal changes a path's discrete Fréchet distance."""
from datastructures import IntPoint, discrete_frechet_distance


def main() raises:
    comptime P = IntPoint
    var a: List[P] = [P(0, 0), P(1, 1), P(2, 0), P(4, 0)]
    var b: List[P] = [P(0, 0), P(1, 0), P(4, 0)]
    print(discrete_frechet_distance[4](a, b))
    b.reverse()
    print(discrete_frechet_distance[4](a, b))
