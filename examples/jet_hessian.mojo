"""Evaluate a Hessian at one point and across a row-major batch."""

from std.collections import Array
from datastructures import (
    MixedJet,
    JetPoint,
    HessianFunction,
    DifferentiationError,
    hessian_at,
    hessian_batch,
)


struct Energy(HessianFunction):
    comptime dimension = 2

    @staticmethod
    def evaluate[
        w: Int
    ](p: JetPoint[2, w]) raises DifferentiationError -> MixedJet[2, w]:
        var x = p[0]
        var y = p[1]
        return x * x * y + y * y


def main() raises:
    var point: Array[Float64, 2] = [2, 3]
    var z = hessian_at[Energy](point)
    var h = z.hessian()
    print(z.value(), h[0][0], h[0][1], h[1][1])
    var points: List[Float64] = [2, 3, 4, 5, 6, 7]
    var jets = hessian_batch[Energy, 2](points)
    print(jets[2].second(1, 0))
