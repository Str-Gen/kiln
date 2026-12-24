"""Spectral comparison inputs with exact dyadic coordinates."""

from orthogonal_inputs import coordinate
from std.math import abs


def coefficients(n: Int) -> List[Float64]:
    var a = List[Float64](capacity=n + 1)
    for k in range(n + 1):
        a.append(Float64((17 * k + 5) % 23 - 11) / Float64(k + 1))
    return a^


def polar(i: Int, g: Int) -> Float64:
    var x = coordinate(i, g)
    return 1 - abs(x) if abs(x) > 0.999 else 5 * x


def azimuth(i: Int, g: Int) -> Float64:
    return Float64((337 * i + 41 * g) % 653 - 326) / 16


from datastructures import SIMDRealFunction
from std.math import cos, exp, sin


def grid_size(g: Int) -> Int:
    comptime sizes = [1, 7, 16, 31, 64, 127, 256, 1027]
    comptime for j in range(8):
        if g == j:
            comptime size = sizes[j]
            return size
    return 256


@fieldwise_init
struct SpectralFunction(SIMDRealFunction):
    var mode: Int

    def evaluate[w: Int](self, x: SIMD[.float64, w]) -> SIMD[.float64, w]:
        if self.mode == 0:
            return 1 + 2 * x
        if self.mode == 1:
            return x * x
        if self.mode == 2:
            return exp(x)
        if self.mode == 3:
            return 1 / (1 + 25 * x * x)
        if self.mode == 4:
            return sin(32 * x)
        if self.mode == 5:
            return cos(313 * x)
        if self.mode == 6:
            return cos(611 * x)
        return sin(1000 * x)
