"""Separate channels and recombine in blue-first order."""
from datastructures import (
    ColorView,
    GrayView,
    PixelOrder,
    split_rgb,
    interleave_rgb,
)


def main() raises:
    var colors: List[UInt8] = [20, 40, 60, 80, 100, 120]
    var (r, g, b) = split_rgb(ColorView(Span(colors), 2, 1))
    print(r, g, b)
    print(
        interleave_rgb[4](
            GrayView(Span(r), 2, 1),
            GrayView(Span(g), 2, 1),
            GrayView(Span(b), 2, 1),
            order=PixelOrder.bgr,
        )
    )
