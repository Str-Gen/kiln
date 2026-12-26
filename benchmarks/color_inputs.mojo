"""Four rows with extra pixels on both sides."""
from std.collections import ImmSpan
from datastructures import ColorView, PixelOrder


def color_bytes(n: Int, channels: Int) -> List[UInt8]:
    var bytes = List[UInt8](capacity=4 * (n + 2) * channels)
    for i in range(4 * (n + 2) * channels):
        bytes.append(UInt8((37 * i + 17 * (i // 11) + 91) % 256))
    return bytes^


def bottom_up(
    bytes: ImmSpan[UInt8, _], n: Int, order: PixelOrder
) raises -> ColorView[bytes.origin]:
    var stride = (n + 2) * order.channels()
    return ColorView(
        bytes,
        n,
        4,
        order=order,
        offset=3 * stride + order.channels(),
        stride=-stride,
    )
