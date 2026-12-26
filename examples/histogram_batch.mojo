from std.collections import ImmSpan
from datastructures import (
    Histogram,
    HistogramAxis,
    MatrixView,
    WeightedBins,
    fill_histogram,
)


def main() raises:
    var bins = HistogramAxis(2, 0, 2)
    var h = Histogram[2, WeightedBins]([bins, bins])
    var coords: List[Float64] = [0, 0, 1, 0, 2, 0, 1, 1, 1, 2]
    var weights: List[Float64] = [1, 2, 3, -0.5, 1.5]
    var rows = MatrixView(ImmSpan(coords), 2, 5)
    print(fill_histogram[4](h, rows, weights))
    var cell = h.at([0, 1])
    print(cell.sum_weights, cell.sum_squares)
