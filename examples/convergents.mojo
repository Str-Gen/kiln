"""Recover the best-known early approximations to 355/113."""
from datastructures import simple_convergents


def main() raises:
    for x in simple_convergents[2](355, 113, 8):
        print(x.coefficient, x.numerator, x.denominator)
