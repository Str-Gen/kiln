"""Adjust the green channel of interleaved pixels in place."""
from std.collections import MutSpan
from datastructures import StridedView, pack_strided


def main() raises:
    var pixels: List[UInt8] = [3, 10, 7, 9, 20, 1, 0, 30, 2, 5, 40, 4]
    var green = StridedView[UInt8, _](MutSpan(pixels), 3, start=1)
    green[1] += 5
    print(pack_strided[4](green))
    print(pack_strided[2](green.every(2, start=1)))
    print(pixels)
