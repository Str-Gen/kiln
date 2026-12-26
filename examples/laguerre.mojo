"""Laguerre polynomials on positive and negative arguments."""
from datastructures import laguerre, laguerre_many


def main() raises:
    print(laguerre(3, 1.0))
    var x: List[Float64] = [-0.5, 0, 0.5, 1, 3]
    print(laguerre_many[4](4, 0.5, x))
    print(laguerre_many[4, derivative=1](4, 0.5, x))
