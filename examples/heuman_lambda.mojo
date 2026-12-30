from std.math import pi
from datastructures import heuman_lambda, heuman_lambda_many


def main() raises:
    var phi = Float64(pi / 4)
    var k = Float64(0.75)
    print(heuman_lambda(k, phi), heuman_lambda(k, phi + pi))
    var moduli: List[Float64] = [0, k, 1]
    var angles: List[Float64] = [phi, phi, phi]
    print(heuman_lambda_many[4](moduli, angles))
