"""Match BGRA to an RGB reference while preserving opacity."""

from datastructures import ColorView, PixelOrder, match_color_histogram


def main() raises:
    var scene: List[UInt8] = [9, 40, 120, 0, 3, 200, 90, 203]
    var target: List[UInt8] = [2, 3, 4, 50, 45, 40]
    var image = ColorView(Span(scene), 2, 1, order=PixelOrder.bgra)
    print(match_color_histogram(image, ColorView(Span(target), 1, 2)))
