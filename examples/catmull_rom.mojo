"""Trace a closed path through nonuniformly spaced waypoints."""
from std.collections import Array
from datastructures import CatmullRom


def main() raises:
    comptime P = Array[Float64, 2]
    var points: List[P] = [[0, 0], [4, 0], [4, 1], [0, 1]]
    var path = CatmullRom[2](points, closed=True)
    var halfway = (path.parameter(1) + path.parameter(2)) / 2
    print(path.value(halfway))
    print(path.tangent(halfway))
    print(path.value(path.max_parameter()))
