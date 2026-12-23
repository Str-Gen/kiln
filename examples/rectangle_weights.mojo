"""Query signed transactions in adjacent half-open regions."""
from datastructures import IntRect, WeightedPoint, rectangle_weights


def main() raises:
    comptime P = WeightedPoint
    var items: List[P] = [P(-1, 0, 3), P(0, 0, 5), P(0, 0, -2), P(1, 1, 7)]
    var regions: List[IntRect] = [
        IntRect(-1, 0, 0, 2),
        IntRect(0, 0, 2, 2),
        IntRect(-1, 0, 2, 2),
    ]
    print("west, east, total", rectangle_weights(items, regions))
