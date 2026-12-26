"""Adapt the panel widths around a narrow peak."""

from datastructures import gauss_kronrod, SIMDIntegrand


struct Peak(SIMDIntegrand):
    def __init__(out self):
        pass

    def evaluate[
        width: Int
    ](self, x: SIMD[.float64, width]) -> SIMD[.float64, width]:
        var t = (x - 0.25) * 64
        return 64 / (1 + t * t)


def main() raises:
    var r = gauss_kronrod[15, 4](Peak(), -1, 1)
    print(r.status, r.value, r.error_estimate)
    print(r.panels, r.evaluations)
