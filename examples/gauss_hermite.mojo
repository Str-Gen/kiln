"""Second moment of a standard normal via x -> sqrt(2) x."""

from std.math import sqrt
from datastructures import gauss_hermite, SIMDIntegrand


struct Square(SIMDIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        return 2 * x * x


def main() raises:
    var area = gauss_hermite[15, 4](Square())
    print(area / sqrt(Float64(3.141592653589793)))
