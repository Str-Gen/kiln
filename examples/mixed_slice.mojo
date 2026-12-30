"""Keep midday counts and report the excluded observations."""

from datastructures import (
    IntegerAxis,
    CategoryAxis,
    MixedAxes,
    MixedHistogram,
    ExcludedMass,
)


def main() raises:
    var h = MixedHistogram(
        MixedAxes((IntegerAxis(0, 24), CategoryAxis[String](["east", "west"])))
    )
    for i in range(24):
        _ = h.fill((i, String("west")), 2)
    var (midday, lost) = h.slice[0](11, 14, ExcludedMass.discard)
    print(midday.total(), lost)
    debug_assert(midday.total() == 6 and lost == 42)
