"""Transfer a histogram from hour-major to channel-major storage."""

from datastructures import IntegerAxis, CategoryAxis, MixedAxes, MixedHistogram


def main() raises:
    var h = MixedHistogram(
        MixedAxes((IntegerAxis(0, 24), CategoryAxis[String](["web", "store"])))
    )
    _ = h.fill((8, String("store")))
    var by_channel = h^.permute[1, 0]()
    print("Store at hour eight", by_channel.at([1, 8]))
