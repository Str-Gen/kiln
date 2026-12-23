"""Look up a window's median and its number of small readings."""
from datastructures import WaveletMatrix


def main() raises:
    var readings: List[UInt64] = [7, 0, 3, 7, 2, 2, 6]
    var index = WaveletMatrix[3](readings)
    print(index.kth(1, 6, 2))
    print(index.count(1, 6, 0, 3), index.count_equal(0, 7, 7))
