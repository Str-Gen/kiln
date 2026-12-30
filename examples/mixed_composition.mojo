"""Add a user-defined unary primitive to an expression."""

from datastructures import MixedJet, UnarySecondDerivative, DifferentiationError


struct Cube(UnarySecondDerivative):
    @staticmethod
    def evaluate[
        w: Int
    ](x: SIMD[.float64, w]) raises DifferentiationError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w], SIMD[.float64, w]
    ]:
        return x * x * x, 3 * x * x, 6 * x


def main() raises:
    comptime J = MixedJet[2]
    var x = J.variable(1, 0)
    var y = J.variable(3, 1)
    var f = (x + y).compose[Cube]()
    print(f.value(), f.first(0), f.second(0, 1))
