from datastructures import (
    Histogram,
    HistogramAxis,
    BinWindow,
    ExcludedMass,
    reduce_histogram,
)


def main() raises:
    var a = HistogramAxis(8, 0, 8)
    var h = Histogram[2]([a, a])
    _ = h.fill([1, 2], 2)
    _ = h.fill([2, 3], 5)
    _ = h.fill([5, 4], 7)
    var result = reduce_histogram[4](
        h, [BinWindow(1, 5, 2), BinWindow(0, 8, 2)], ExcludedMass.discard
    )
    print(result.bins.at([0, 1]), result.discarded)
