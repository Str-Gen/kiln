"""Match to the nearest occupied reference levels and reuse the table."""

from datastructures import GrayView, histogram_match_map


def main() raises:
    var scene: List[UInt8] = [10, 10, 40, 100]
    var target: List[UInt8] = [20, 70, 70, 250]
    var image = GrayView(Span(scene), 2, 2)
    var levels = histogram_match_map(image, GrayView(Span(target), 4, 1))
    print(levels[10], levels[40], levels[100])
    print(levels.apply[4](image))
