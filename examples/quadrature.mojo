"""Integrate supplied samples, preserving their order and orientation."""

from datastructures import composite_trapezoid


def main() raises:
    var time: List[Float64] = [0, 0.25, 1, 3]
    var speed: List[Float64] = [0, 1, 4, 12]
    print(composite_trapezoid(time, speed))  # 18, the distance under speed=4t.
