from datastructures import ellint_rj_many


def main() raises:
    var x: List[Float64] = [0, 1, 4]
    var y: List[Float64] = [1, 2, 1]
    var z: List[Float64] = [2, 3, 5]
    var p: List[Float64] = [1, 4, -2]
    print(ellint_rj_many[4](x, y, z, p))
