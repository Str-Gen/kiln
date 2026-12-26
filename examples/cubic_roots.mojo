"""Recover the crossing and the tangency of a cubic."""
from datastructures import cubic_roots


def main() raises:
    # (x + 2)(x - 1)^2
    for root in cubic_roots[4](1, 0, -3, 2):
        print(root)
