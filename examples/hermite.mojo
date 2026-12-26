"""Choose between physicists' and probabilists' Hermite polynomials."""
from datastructures import hermite, hermite_many


def main() raises:
    print(hermite(3, 1), hermite[probabilists=True](3, 1))
    var x: List[Float64] = [-2, -1, 0, 1, 2]
    print(hermite_many[4](4, x))
    print(hermite_many[4, probabilists=True, derivative=2](4, x))
