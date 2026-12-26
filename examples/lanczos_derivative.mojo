"""Estimate velocity and acceleration over a uniform series, including endpoints."""
from datastructures import LanczosDerivative


def main() raises:
    var positions: List[Float64] = [0, 0.25, 1, 2.25, 4, 6.25, 9, 12.25, 16]
    var speed = LanczosDerivative[1](0.5, radius=2, degree=2)
    var acceleration = LanczosDerivative[2](0.5, radius=2, degree=2)
    print(speed.apply[4](positions))
    print(acceleration.at(positions, 0), acceleration.at(positions, 8))
