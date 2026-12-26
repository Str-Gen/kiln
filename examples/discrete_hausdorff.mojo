"""Locate the pair responsible for the larger directed distance."""
from datastructures import (
    IntPoint,
    discrete_hausdorff_distance,
    directed_hausdorff_distance,
)


def main() raises:
    comptime P = IntPoint
    var a: List[P] = [P(0, 0), P(4, 0)]
    var b: List[P] = [P(0, 0), P(3, 0), P(4, 3)]
    var forward = directed_hausdorff_distance(a, b)
    var both = discrete_hausdorff_distance[4](a, b)
    print(forward.distance(), both.distance())
    print(both.first_index, both.second_index, both.from_second)
