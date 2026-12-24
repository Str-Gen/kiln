"""Fit a smooth peak and query the resulting first-kind series."""
from datastructures import (
    SIMDRealFunction,
    chebyshev_interpolate,
    chebyshev_approximate,
)


@fieldwise_init
struct Peak(SIMDRealFunction):
    var curvature: Float64

    def evaluate[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        return 1 / (1 + self.curvature * x * x)


def main() raises:
    var peak = Peak(25)
    var coarse = chebyshev_interpolate[4](peak, 12)
    var fit = chebyshev_approximate[4](peak, tolerance=1e-12)
    print("terms", len(fit.coefficients()))
    print("center", coarse.value(0), fit.value(0))
    print("area", fit.integral())
    print("slope at 0.2", fit.derivative().value(0.2))
