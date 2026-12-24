"""One period of equally spaced readings, interpolated across the seam."""
from datastructures import CardinalTrigonometric


def main() raises:
    var readings: List[Float64] = [3.0, 1.0, -1.0, 1.0]
    var wave = CardinalTrigonometric(readings, 0.0, 0.25)
    var times: List[Float64] = [-0.125, 0.0, 0.125, 0.875, 1.125]
    print(wave.values[4](times))
    print(wave.derivative(0.25))
    print(wave.integral(), wave.squared_l2())
