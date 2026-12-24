"""Evaluate a weighted polynomial and its slope on the unit interval."""
from datastructures import jacobi, jacobi_many


def main() raises:
    var xs: List[Float64] = [-1, -0.5, 0, 0.5, 1]
    print("values", jacobi_many[4](3, 1, 2, xs))
    print("slopes", jacobi_many[4, derivative=1](3, 1, 2, xs))
    print("right endpoint", jacobi(3, 1, 2, 1))
