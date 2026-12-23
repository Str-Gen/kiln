"""Padded row-major grayscale data and borrowed windows."""

from datastructures import (
    SummedAreaTable,
    GrayView,
)


def main() raises:
    var pixels: List[UInt8] = [10, 20, 30, 255, 40, 50, 60, 255]
    var image = GrayView(Span(pixels), 3, 2, stride=4)
    var inset = image.window(1, 0, 2, 2)
    for row in inset.rows():
        row[0] += 1
    print("Padded image", pixels)

    var sums = SummedAreaTable(inset)
    print("Window total", sums.rectangle_sum(0, 0, 2, 2))
