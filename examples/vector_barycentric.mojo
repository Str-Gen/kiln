from std.collections import Array
from datastructures import VectorBarycentricRational


def main() raises:
    var times: List[Float64] = [0, 1, 2]
    var points: List[Array[Float64, 2]] = [[0, 0], [1, 1], [2, 4]]
    var curve = VectorBarycentricRational[2](times, points, 2)
    print(curve.value(1.5))
    print(curve.tangent(1.5))
