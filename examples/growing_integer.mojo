"""Count integer temperatures while expanding both ends of the scale."""

from datastructures import GrowingHistogram, GrowingIntegerAxis


def main() raises:
    var h = GrowingHistogram[GrowingIntegerAxis](GrowingIntegerAxis(0, 1), 100)
    for x in [2, -2, 0, 1, -1, 2, 3]:
        _ = h.fill(x)
    var axis = h.axis()
    for i in range(len(h)):
        print(axis.low() + i, h.at(i))
