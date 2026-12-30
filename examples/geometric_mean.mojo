"""Average multiplicative growth factors."""

from datastructures import GeometricMean


def main() raises:
    var growth: List[Float64] = [1.1, 0.9, 1.05]
    var g = GeometricMean()
    g.add_all(growth)
    print("Compound growth", g.value() - 1)
