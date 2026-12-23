"""Merge weighted samples collected in two batches."""
from datastructures import WeightedHistogram


def main() raises:
    var left = WeightedHistogram([0.0, 1.0, 4.0])
    var right = WeightedHistogram([0.0, 1.0, 4.0])
    left.fill(2.0, 3.0)
    right.fill(1.0, -0.5)
    right.fill(5.0)
    left.merge(right)
    print(left[1].sum_weights, left[1].sum_squares)
    print(left.overflow().sum_weights)
