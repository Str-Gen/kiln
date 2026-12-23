"""Byte analysis on padded grayscale images."""

from datastructures import (
    squared_distance_transform,
    gray_erosion,
    gray_dilation,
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

    print("Local minima", gray_erosion(image, 3, 1))
    print("Local maxima", gray_dilation(image, 1, 3))

    var mask: List[UInt8] = [0, 255, 0, 0, 0, 0]
    print(
        "Squared distances",
        squared_distance_transform(GrayView(Span(mask), 3, 2)),
    )
