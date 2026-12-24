"""Find the x coordinates at which (x^2 - 5)^2 reaches 16."""
from datastructures import quartic_roots


def main() raises:
    for root in quartic_roots[4](1, 0, -10, 0, 9):
        print(root)
