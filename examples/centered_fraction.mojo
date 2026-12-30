from datastructures import BigRational, CenteredContinuedFraction


def main() raises:
    var exact = CenteredContinuedFraction(BigRational(7, 4))
    print(exact.coefficients(), exact.convergent())
    var short = CenteredContinuedFraction(
        Float64(3.141592653589793), max_terms=2
    )
    print(short.coefficients(), short.convergent(), short.is_exact())
