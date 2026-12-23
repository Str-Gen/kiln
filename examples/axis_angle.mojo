from std.math import pi
from datastructures import FixedVectorView, rotation_quaternion


def main() raises:
    var axis: Array[Float64, 3] = [0, 0, 1]
    var q = rotation_quaternion(FixedVectorView(axis), pi / 2)
    print(q.w, q.x, q.y, q.z)
