"""Smooth a periodic signal across its seam."""

from datastructures import CircularPlan


def main() raises:
    var data: List[Float64] = [8, 2, 4, 6]
    var kernel: List[Float64] = [0.5, 0.25, 0, 0.25]
    var plan = CircularPlan(len(data))
    print(plan.convolve(data, kernel))
