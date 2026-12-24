"""A generalized continued fraction for the golden ratio."""
from datastructures import continued_fraction_b, continued_fraction_a


def main() raises:
    var ratio = continued_fraction_b[2](
        lambda (i: Int): (Float64(1), Float64(1)), 64
    )
    print(ratio.value, ratio.terms, ratio.status)
    var reciprocal = continued_fraction_a(
        lambda (i: Int): (Float64(1), Float64(1)), 64
    )
    print(reciprocal.value)
