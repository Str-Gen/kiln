"""Byte analysis on padded grayscale images."""

from datastructures import (
    otsu_threshold,
    binary_threshold,
    GrayView,
    equalize_histogram,
)


def main() raises:
    var pixels: List[UInt8] = [4, 4, 8, 255, 1, 16, 16, 255]
    var image = GrayView(Span(pixels), 3, 2, stride=4)
    print("Equalized", equalize_histogram(image))

    var cut = otsu_threshold(image)
    if cut:
        print("Threshold", cut.value(), binary_threshold(image, cut.value()))
