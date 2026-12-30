"""Remove an isolated bright pixel."""

from std.collections import ImmSpan
from datastructures import GrayView, gray_opening


def main() raises:
    var x: List[UInt8] = [5, 5, 90, 5, 5]
    print(gray_opening(GrayView(ImmSpan(x), 5, 1), 3, 1))
