from datastructures import Quaternion


def main() raises:
    var q = Quaternion(1, 2, 3, 4)
    var identity = q.hamilton_product(q.inverse())
    print(identity.w, identity.x, identity.y, identity.z)
