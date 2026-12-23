"""Keep a selected range, grouping rows in pairs and columns in threes."""
from datastructures import (
    BinWindow,
    ExcludedMass,
    DenseHistogram2D,
    IntegerAxis,
    crop_and_rebin,
    project_rows,
)


def main() raises:
    var h = DenseHistogram2D(IntegerAxis(10, 16), IntegerAxis(0, 5))
    h.fill(10, 0, 9)
    h.fill(12, 2, 4)
    h.fill(15, 4, 3)
    var result = crop_and_rebin(
        h, BinWindow(1, 6, 2), BinWindow(0, 5, 3), ExcludedMass.discard
    )
    var rows = project_rows(result.bins)
    print("first and last", rows[0], rows[2])
    print("excluded", result.discarded)
