"""Integrate supplied samples, preserving their order and orientation."""

from datastructures import gauss_legendre, composite_trapezoid


def main() raises:
    var time: List[Float64] = [0, 0.25, 1, 3]
    var speed: List[Float64] = [0, 1, 4, 12]
    print(composite_trapezoid(time, speed))  # 18, the distance under speed=4t.
    # A two-point Gauss rule integrates cubics exactly in real arithmetic.
    print(gauss_legendre[2](lambda x: x * x * x, 0, 2))  # Approximately 4.
