"""Separate coarse and fine changes on a short sensor trace."""

from datastructures import HaarPyramid


def main() raises:
    var x: List[Float64] = [3, 5, 4, 4, 9, 7, 8]
    var p = HaarPyramid(x, 2)
    print("Approximation", p.approximation())
    print("Finest details", p.detail(1))
    print("Original", p.reconstruct())
