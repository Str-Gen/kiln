"""Merge two independent shards with the same hour and channel axes."""

from datastructures import IntegerAxis, CategoryAxis, MixedAxes, MixedHistogram


def main() raises:
    var axes = MixedAxes(
        (IntegerAxis(0, 24), CategoryAxis[String](["web", "store"]))
    )
    var a = MixedHistogram(axes.copy())
    var b = MixedHistogram(axes^)
    _ = a.fill((8, String("web")), UInt64(3))
    _ = b.fill((8, String("web")), UInt64(5))
    var total = a.merged[8](b)
    print(total.at([8, 0]))
