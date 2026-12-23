"""Scalar grayscale analysis. See docs/image-analysis.md."""

from std.collections import Array
from .raster import GrayView


comptime _Magnitude = SIMD[DType.uint128, 1]
comptime _Histogram = Array[Int, 256]


def _histogram(image: GrayView[_]) -> _Histogram:
    var counts = _Histogram(fill=0)
    if image.width():
        for row in image.rows():
            for value in row:
                counts[Int(value)] += 1
    return counts^


def equalize_histogram(image: GrayView[_]) -> List[UInt8]:
    """Return floor(255*cumulative_count/N) per byte, including ties.

    Borrow N pixels without mutation. Return a new packed list, empty
    on either empty axis. Constant images yield 255. O(N+256) work
    and O(256) extra space beyond the output.
    """
    var n = image.width() * image.height()
    if not n:
        return List[UInt8]()
    var counts = _histogram(image)
    var mapping = Array[UInt8, 256](fill=0)
    var cumulative = 0
    for i in range(256):
        cumulative += counts[i]
        mapping[i] = UInt8((_Magnitude(cumulative) * 255) // _Magnitude(n))
    var result = List[UInt8](capacity=n)
    for row in image.rows():
        for value in row:
            result.append(mapping[Int(value)])
    return result^
