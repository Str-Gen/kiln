"""Integrate a shifted Cauchy profile on the real line."""

from datastructures import sinh_sinh, SIMDIntegrand


struct Profile(SIMDIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        var z = (x - 12) / 2
        return 0.5 / (1 + z * z)


def main() raises:
    var r = sinh_sinh[4](Profile(), center=12, scale=2)
    print(r.status, r.value, r.error_estimate, r.evaluations)
