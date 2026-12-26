"""Start and finish a segment at rest with zero jerk."""
from datastructures import SepticHermite


def main() raises:
    var x: List[Float64] = [0.0, 2.0]
    var y: List[Float64] = [0.0, 1.0]
    var zero: List[Float64] = [0.0, 0.0]
    var curve = SepticHermite(x, y, zero, zero, zero)
    var q: List[Float64] = [1.5, 0.0, 1.0, 2.0, 0.25]
    print(curve.values[4](q))
    print(curve.derivative[3](1.0))
