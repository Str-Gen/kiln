"""Keep half-second latency bins stable as slower requests arrive."""

from datastructures import GrowingHistogram, GrowingRegularAxis


def main() raises:
    var h = GrowingHistogram[GrowingRegularAxis](
        GrowingRegularAxis(1, 0.5, 1), 100
    )
    for x in [0.8, 1.3, 1.7, 1.6, 2.1]:
        _ = h.fill(x)
    var grid = h.axis()
    for i in range(len(h)):
        print(grid.edge(i), "to", grid.edge(i + 1), "seconds", h.at(i))
