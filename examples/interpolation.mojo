"""Interpolate on a checked row-major temperature grid."""

from datastructures import (
    BarycentricRational,
    UniformCubicSpline,
    CubicHermite,
    BilinearGrid,
)


def main() raises:
    var readings: List[Float64] = [12, 14, 16, 20, 24, 28]
    var grid = BilinearGrid(readings, 2, 3, dx=2, dy=4)
    print(grid.value(1, 2))  # 17.5, the average of the first four neighbors.
    print(grid.value(4, 4))  # 28, the final corner is included.
    var x: List[Float64] = [0, 1, 3]
    var y: List[Float64] = [0, 1, 9]
    var slopes: List[Float64] = [0, 2, 6]
    var curve = CubicHermite(x, y, slopes)
    print(curve.value(2), curve.derivative(2))  # 4 and 4 for x squared.
    var samples: List[Float64] = [0, 1, 4, 9]
    var smooth = UniformCubicSpline(samples)  # Natural at both ends.
    var clamped = UniformCubicSpline(
        samples, left_slope=Float64(0), right_slope=Float64(6)
    )
    print(smooth.value(0.5), clamped.value(0.5))
    var local = BarycentricRational(x, y, degree=2)
    print(local.value(2))  # 4, using all three samples.

    var ordered: List[Float64] = [0, 0.5, 1, 1, 2, 3]
    print(curve.values_sorted(ordered))
    print(curve.derivatives_sorted(ordered))
