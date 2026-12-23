"""Update one row-major grid without rebuilding its rectangle index."""
from datastructures import Fenwick2D


def main() raises:
    var grid = Fenwick2D(2, 3, [4, 1, -1, 2, 7, 3])
    print("first two columns", grid.prefix_sum(2, 2))
    grid.add(0, 2, 6)
    grid.set(1, 1, 0)
    print("last two columns", grid.rectangle_sum(0, 1, 2, 3))
    print("all cells", grid.prefix_sum(2, 3))
