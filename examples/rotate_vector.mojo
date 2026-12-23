from std.math import pi
from datastructures import FixedVectorView, rotation_quaternion, rotate_vector


def main() raises:
    var axis: Array[Float64, 3] = [0, 0, 1]
    var v: Array[Float64, 3] = [1, 0, 0]
    var q = rotation_quaternion(FixedVectorView(axis), pi / 2)
    var r = rotate_vector(q, FixedVectorView(v))
    print(r[0], r[1], r[2])
