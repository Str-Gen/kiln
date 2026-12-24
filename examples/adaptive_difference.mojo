"""High-order centered and endpoint derivatives with explicit budgets."""
from std.math import exp, log
from datastructures import (
    adaptive_difference,
    adaptive_differences,
    DifferenceFunction,
)


@fieldwise_init
struct Decay(DifferenceFunction):
    var rate: Float64

    def evaluate[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        return exp(-self.rate * x)


def main() raises:
    var a = adaptive_difference[6](lambda (x: Float64): exp(x), 1.0, step=0.25)
    var b = adaptive_difference[4, 1](
        lambda (x: Float64): log(1 + x), 0.0, step=0.125
    )
    print(a.value, a.error, a.evaluations, a.status)
    print(b.value, b.error, b.evaluations, b.status)

    var t: List[Float64] = [0, 1, 2, 3, 4]
    for estimate in adaptive_differences[4, 1, 4](Decay(0.5), t):
        print(estimate.value, estimate.evaluations)
