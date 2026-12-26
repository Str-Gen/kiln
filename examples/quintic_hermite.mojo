"""Interpolate positions, velocities and accelerations at irregular times."""
from datastructures import QuinticHermite


def main() raises:
    var t: List[Float64] = [0.0, 1.0, 3.0]
    var position: List[Float64] = [0.0, 1.0, 5.0]
    var speed: List[Float64] = [0.0, 1.5, 0.0]
    var acceleration: List[Float64] = [0.0, 0.0, 0.0]
    var path = QuinticHermite(t, position, speed, acceleration)
    var times: List[Float64] = [0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0]
    print(path.values_sorted[4](times))
    print(path.derivatives_sorted[2, 4](times))
