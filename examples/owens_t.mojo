"""Evaluate the bivariate normal wedge integral and a batch of slopes."""
from datastructures import owens_t, owens_t_many


def main() raises:
    print(owens_t(0, 1))
    var heights: List[Float64] = [0, 0.5, 1, 1.5, 2]
    var slopes: List[Float64] = [0.5, -1, 1, 1.5, 2]
    print(owens_t_many[4](heights, slopes))
