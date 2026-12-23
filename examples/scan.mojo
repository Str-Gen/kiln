"""Compute half-open batch boundaries, including an empty batch."""

from std.sys import simd_width_of
from datastructures import IntSum, exclusive_scan, inclusive_scan


def main():
    var counts: List[Int] = [3, 0, 2, 4]
    var starts = exclusive_scan[IntSum](Span(counts), 10)
    comptime width = simd_width_of[Int]()
    var ends = inclusive_scan[IntSum, width](Span(counts), 10)
    for i in range(len(counts)):
        print(starts[i], ends[i])
