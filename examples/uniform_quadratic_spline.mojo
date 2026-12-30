from datastructures import UniformQuadraticSpline


def main() raises:
    var samples: List[Float64] = [1, 0, 1, 4]
    var curve = UniformQuadraticSpline(
        samples, origin=-1, left_slope=Float64(-2)
    )
    print(curve.value(0.25))
    print(curve.derivative(0.25))
