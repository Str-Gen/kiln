"""Monotone shape between irregular samples, including a flat run."""
from datastructures import pchip


def main() raises:
    var t: List[Float64] = [0.0, 0.25, 1.0, 3.0, 4.0, 5.0]
    var y: List[Float64] = [0.0, 0.5, 1.5, 1.5, 3.0, 3.5]
    var curve = pchip[4](t, y)
    var q: List[Float64] = [0.0, 0.75, 2.0, 3.5, 5.0]
    print(curve.values_sorted(q))
    print(curve.derivative(2.0))
