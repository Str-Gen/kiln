"""Real Legendre polynomials with the Condon–Shortley phase."""
from datastructures import legendre_p, legendre_p_many


def main() raises:
    print(legendre_p(2, 0.5))
    print(legendre_p(3, 1, 0.5), legendre_p(3, -1, 0.5))
    var x: List[Float64] = [-1, -0.5, 0, 0.5, 1]
    print(legendre_p_many[4](4, 2, x))
