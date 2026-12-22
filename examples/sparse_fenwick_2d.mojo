"""Query an enormous grid with only three editable cells."""
from datastructures import SparseFenwick2D


def main() raises:
    var side = 1_000_000_000
    var locations: List[Tuple[Int, Int]] = [(1, 3), (5, 7), (side - 1, 2)]
    var grid = SparseFenwick2D(side, side, locations)
    grid.add(1, 3, 7)
    grid.set(5, 7, 10)
    grid.add(side - 1, 2, -3)
    print("first rows", grid.prefix_sum(6, side))
    print("first columns", grid.rectangle_sum(0, 0, side, 4))
