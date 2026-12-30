"""Keep unknown services while ignoring observations outside a shift."""

from datastructures import (
    IntegerAxis,
    CategoryAxis,
    FlowBins,
    MixedAxes,
    MixedHistogram,
)


def main() raises:
    var axes = MixedAxes(
        (IntegerAxis(9, 17), CategoryAxis[String](["api", "worker"]))
    )
    var h = MixedHistogram(
        axes^, [FlowBins(False, False), FlowBins(False, True)]
    )
    _ = h.fill((12, String("api")), 3)
    _ = h.fill((13, String("cache")))
    var saved = h.fill((17, String("worker")), 10)
    print(h.total(), h.at([4, 2]), saved)
    debug_assert(h.total() == 4 and not saved)
