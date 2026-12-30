"""Combine hours into six-hour blocks while retaining the channel."""

from datastructures import IntegerAxis, CategoryAxis, MixedAxes, MixedHistogram


def main() raises:
    var h = MixedHistogram(
        MixedAxes((IntegerAxis(0, 24), CategoryAxis[String](["web", "store"])))
    )
    for hour in [6, 8, 10, 12]:
        _ = h.fill((hour, String("web")))
    var blocks = h.coarsen[0, 4](6)
    print("Web requests from 06 to 12", blocks.at([1, 0]))
