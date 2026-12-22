"""Interpolate on a checked row-major temperature grid."""

from datastructures import BilinearGrid


def main() raises:
    var readings: List[Float64] = [12, 14, 16, 20, 24, 28]
    var grid = BilinearGrid(readings, 2, 3, dx=2, dy=4)
    print(grid.value(1, 2))  # 17.5, the average of the first four neighbors.
    print(grid.value(4, 4))  # 28, the final corner is included.
