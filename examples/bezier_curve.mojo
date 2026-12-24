"""Evaluate the position and velocity along a quadratic arc."""
from std.collections import Array
from datastructures import BezierCurve


def main() raises:
    comptime P = Array[Float64, 2]
    var points: List[P] = [[0, 0], [1, 2], [2, 0]]
    var arc = BezierCurve[2](points)
    print(arc.value(0.5))
    print(arc.tangent(0.5))
    var times: List[Float64] = [0.0, 0.25, 0.5, 0.75, 1.0]
    for point in arc.values[4](times):
        print(point)
