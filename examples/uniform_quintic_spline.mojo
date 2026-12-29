from datastructures import UniformQuinticSpline


def main() raises:
    var y: List[Float64] = [0, 1, 4, 9, 16, 25, 36, 49]
    var curve = UniformQuinticSpline(y)
    print(curve.value(2.5))
    print(curve.derivative(2.5))
    print(curve.derivative[2](2.5))
