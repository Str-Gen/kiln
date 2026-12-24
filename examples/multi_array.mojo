from std.collections import Array
from datastructures import MultiArray


def main() raises:
    # Two frames, two rows, three samples and one guard per row.
    var frame = MultiArray[Float64, 3]([2, 2, 3], fill=0, padding=1)
    frame[1, 0, 2] = 4.5
    print(len(frame), len(frame.storage()))
    print(frame[1, 0, 2])
    var coords: Array[SIMD[.int, 2], 3] = [
        SIMD[.int, 2](0, 1),
        SIMD[.int, 2](1, 0),
        SIMD[.int, 2](1, 2),
    ]
    print(frame.offsets(coords))
