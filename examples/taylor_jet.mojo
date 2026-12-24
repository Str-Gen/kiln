"""Forward differentiation of exp(x) * sin(x) at several arguments."""
from datastructures import (
    TaylorJet,
    JetFunction,
    DifferentiationError,
    jet_derivatives,
)


struct ExpSin(JetFunction):
    @staticmethod
    def evaluate[
        order: Int, width: Int
    ](x: TaylorJet[order, width]) raises DifferentiationError -> TaylorJet[
        order, width
    ]:
        var s, _ = x.sincos()
        return x.exp() * s


def main() raises:
    var x = TaylorJet[4].variable(0.0)
    var y = ExpSin.evaluate(x)
    for k in range(5):
        print(k, y.coefficient(k), y.derivative(k))
    var points: List[Float64] = [-1, -0.5, 0, 0.5, 1]
    print(jet_derivatives[2, 4, ExpSin](points))
