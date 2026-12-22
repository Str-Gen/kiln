"""Stream ordered values with segment boundaries."""

from datastructures import (
    IntSum,
    segmented_inclusive_scan,
)


def main() raises:
    var values: List[Int] = [3, 5, 4, 8, -2, 6]
    var flags: List[UInt8] = [0, 0, 1, 0, 0, 1]
    print(segmented_inclusive_scan[IntSum](values, flags))
