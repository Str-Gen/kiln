"""Convert three primaries to 8-bit gray and back to RGB."""
from datastructures import GrayView, ColorView, rgb_to_gray, gray_to_rgb


def main() raises:
    var colors: List[UInt8] = [255, 0, 0, 0, 255, 0, 0, 0, 255]
    var gray = rgb_to_gray[4](ColorView(Span(colors), 3, 1))
    print(gray)
    print(gray_to_rgb(GrayView(Span(gray), 3, 1)))
