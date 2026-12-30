"""Classify a calendar day, a latency and a named service together."""

from datastructures import MixedAxes, IntegerAxis, VariableAxis, CategoryAxis


def main() raises:
    var axes = MixedAxes(
        (
            IntegerAxis(1, 32),
            VariableAxis([0, 10, 50, 100, 500]),
            CategoryAxis[String](["api", "worker"]),
        )
    )
    var bins = axes.indices((7, 50.0, String("worker")))
    print(bins[0], bins[1], bins[2])
    debug_assert(bins[0] == 6 and bins[1] == 2 and bins[2] == 1)
