from datastructures import Quaternion, slerp_shortest


def main() raises:
    var a = Quaternion(1, 0, 0, 0)
    var b = Quaternion(0, 0, 0, 1)
    var q = slerp_shortest(a, b, 0.5)
    print(q.w, q.x, q.y, q.z)
