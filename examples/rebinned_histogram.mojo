"""Group adjacent bins, keeping the final short group and both flows."""
from datastructures import (
    RegularHistogram,
    RebinnedHistogram,
    RebinRemainder,
    RebinFlow,
)


def main() raises:
    var h = RegularHistogram(5, 0.0, 5.0)
    for x in [-1, 0, 1, 1, 3, 4, 7]:
        h.fill(Float64(x))
    var grouped = RebinnedHistogram(h, 2, RebinRemainder.keep, RebinFlow.keep)
    for i in range(len(grouped)):
        print(grouped.source_range(i), grouped[i])
    print("flows", grouped.underflow(), grouped.overflow())
