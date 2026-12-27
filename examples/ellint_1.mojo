"""Quarter period and a partial arc, with modulus k and angle in radians."""
from datastructures import ellint_1


def main() raises:
    var k = Float64(0.75)
    print("Quarter period", ellint_1(k))
    print("First 0.3 radians", ellint_1(k, 0.3))
