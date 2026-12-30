from std.math import pi
from datastructures import jacobi_zeta, jacobi_zeta_many


def main() raises:
    var k = Float64(0.75)
    var phi = Float64(pi / 4)
    print(jacobi_zeta(k, phi), jacobi_zeta(k, phi + pi))
    var moduli: List[Float64] = [0, k, 1]
    var angles: List[Float64] = [phi, phi, phi]
    print(jacobi_zeta_many[4](moduli, angles))
