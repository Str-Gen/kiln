"""Limit each histogram bin to twice the mean, rounded up."""

from datastructures import GrayView, clipped_histogram_map, equalize_clipped


def main() raises:
    var scene: List[UInt8] = [13, 13, 13, 13, 55, 90, 90, 200]
    var image = GrayView(Span(scene), 4, 2)
    var levels = clipped_histogram_map(image, 2)
    print(levels[13], levels[90], levels[200])
    print(equalize_clipped[4](image, 2))
