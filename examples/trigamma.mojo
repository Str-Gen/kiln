"""Reciprocal-square sums from trigamma differences."""
from datastructures import trigamma, trigamma_many


def main() raises:
    print(trigamma(1) - trigamma(11))
    var x: List[Float64] = [0.5, 1, 2, 3.5, 4]
    print(trigamma_many[4](x))
