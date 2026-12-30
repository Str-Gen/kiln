"""Keep complete four-day groups and count the remaining days separately."""

from datastructures import (
    IntegerAxis,
    MixedAxes,
    MixedHistogram,
    RebinRemainder,
)


def main() raises:
    var h = MixedHistogram(MixedAxes((IntegerAxis(0, 11),)))
    for day in range(11):
        _ = h.fill((day,))
    var (blocks, discarded) = h.rebin[0](4, RebinRemainder.to_overflow)
    print("Remainder", blocks.at([2]), "discarded", discarded)
