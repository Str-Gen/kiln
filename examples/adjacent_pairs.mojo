"""Read consecutive differences in either logical direction."""
from std.collections import ImmSpan
from datastructures import adjacent_pairs, StridedView


def main() raises:
    var readings: List[Int] = [3, 5, 9, 14]
    for pair in adjacent_pairs(ImmSpan(readings)):
        print(pair.second() - pair.first())
    var backwards = StridedView(ImmSpan(readings), 1).reversed()
    for pair in adjacent_pairs(backwards):
        print(pair.first(), pair.second())
