"""Modified Akima interpolation with an explicit initial tangent."""
from datastructures import makima


def main() raises:
    var x: List[Float64] = [0.0, 1.0, 2.0, 4.0, 5.0]
    var y: List[Float64] = [0.0, 2.0, 3.0, 1.0, 0.0]
    var curve = makima[4](x, y, left_slope=0.0)
    print(curve.value(1.5), curve.derivative(1.5))
    print(curve.derivative(0.0))
