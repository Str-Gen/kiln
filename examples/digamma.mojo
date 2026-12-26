"""The derivative of the gamma logarithm on either side of zero."""
from datastructures import digamma, digamma_many, PlainSeries


def main() raises:
    var x: List[Float64] = [-1.25, -0.5, 0.5, 1, 1.5, 3, 7]
    print(digamma_many[4](x))
    print(digamma[PlainSeries](3) - digamma[PlainSeries](2))
