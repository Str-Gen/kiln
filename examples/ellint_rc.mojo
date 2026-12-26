from datastructures import ellint_rc, ellint_rc_many


def main() raises:
    print(ellint_rc(0, 1))
    var x: List[Float64] = [1, 2, 4]
    var y: List[Float64] = [1, 3, -1]
    print(ellint_rc_many[4](x, y))
