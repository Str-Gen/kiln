"""Summarize queue latency by region, omitting out-of-range observations."""

from datastructures import (
    IntegerAxis,
    VariableAxis,
    CategoryAxis,
    MixedAxes,
    MixedHistogram,
)


def main() raises:
    var h = MixedHistogram(
        MixedAxes(
            (
                IntegerAxis(1, 8),
                VariableAxis([0, 10, 50, 100]),
                CategoryAxis[String](["east", "west"]),
            )
        )
    )
    _ = h.fill((1, 12.5, String("west")), 2)
    _ = h.fill((3, 45.0, String("west")), 4)
    _ = h.fill((8, 40.5, String("west")), 8)
    var summary = h.project[2, 1](inner=True)
    var b = summary.indices((String("west"), 35.0))
    print(summary.at(b), h.total())
    debug_assert(summary.at(b) == 6 and h.total() == 14)
