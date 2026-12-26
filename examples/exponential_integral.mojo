"""Evaluate the real principal value and a positive attenuation integral."""
from datastructures import expint_ei, expint_n, expint_ei_many, expint_n_many


def main() raises:
    print(expint_ei(-1), -expint_n[1](1))
    var optical_depths: List[Float64] = [0.125, 0.5, 1, 1.5, 2, 8, 64]
    print(expint_ei_many[4](optical_depths))
    print(expint_n_many[3, 4](optical_depths))
