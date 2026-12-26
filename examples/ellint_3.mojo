"""Third-kind integrals with a different characteristic at each point."""
from datastructures import ellint_3_many


def main() raises:
    var k: List[Float64] = [0.3, 0.3, 0.3]
    var v: List[Float64] = [-1, 0, 0.5]
    var phi: List[Float64] = [0.7, 0.7, 0.7]
    print(ellint_3_many[4](k, v, phi))
