"""Borrow BGR rows with padding and edit a pixel through a crop."""
from datastructures import ColorView, PixelOrder, RGBA8


def main() raises:
    var pixels: List[UInt8] = [30, 20, 10, 0, 60, 50, 40, 0]
    var image = ColorView(Span(pixels), 1, 2, order=PixelOrder.bgr, stride=4)
    var lower = image.window(0, 1, 1, 1)
    lower.set_pixel(0, 0, RGBA8(90, 80, 70))
    print(image[0, 1].red, pixels)
