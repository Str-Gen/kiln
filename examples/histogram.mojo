"""Group readings into four intervals and find each group's start offset."""

from datastructures import IntSum, RegularHistogram, exclusive_scan


def main() raises:
    var readings: List[Float64] = [-1.0, 0.0, 0.25, 1.5, 3.75, 4.0]
    var histogram = RegularHistogram(4, 0.0, 4.0)
    histogram.fill_many(Span(readings))
    histogram.fill(1.0)

    var counts = histogram.counts_for_scan()
    var starts = exclusive_scan[IntSum](Span(counts))
    for i in range(len(histogram)):
        print("bin", i, "count", histogram[i], "start", starts[i])
    print("below", histogram.underflow(), "above", histogram.overflow())
