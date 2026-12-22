"""Count two signed coordinates, keeping all flow combinations."""
from datastructures import DenseHistogram2D, IntegerAxis


def main() raises:
    var h = DenseHistogram2D(IntegerAxis(-1, 2), IntegerAxis(10, 12))
    h.fill(0, 11, 3)
    h.fill(-8, 14)
    print("inside", h.count(1, 1))
    print("low row, high column", h.count(-1, 2))
    print(h.counts())
