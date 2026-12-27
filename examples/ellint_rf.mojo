from datastructures import ellint_rf


def main() raises:
    var modulus = Float64(0.5)
    print(ellint_rf(0, 1 - modulus * modulus, 1))
