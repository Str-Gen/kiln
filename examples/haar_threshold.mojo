"""Suppress small changes without mutating the decomposition."""

from datastructures import HaarPyramid


def main() raises:
    var data: List[Float64] = [3, 3.1, 2.9, 3, 8.1, 7.9, 8, 8]
    var p = HaarPyramid(data)
    print("Hard", p.threshold(0.25))
    print("Soft", p.threshold[True](0.25))
