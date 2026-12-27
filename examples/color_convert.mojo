"""Flatten a straight-alpha image onto black."""
from datastructures import ColorView, PixelOrder, convert_color


def main() raises:
    var data: List[UInt8] = [255, 80, 20, 128, 255, 255, 255, 0]
    var input = ColorView(Span(data), 2, 1, order=PixelOrder.rgba)
    print(convert_color[8](input, PixelOrder.rgb))
