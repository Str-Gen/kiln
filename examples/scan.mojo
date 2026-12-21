"""Compute half-open batch boundaries, including an empty batch."""

from datastructures import IntSum, exclusive_scan, inclusive_scan


def main():
    var counts: List[Int] = [3, 0, 2, 4]
    var starts = exclusive_scan[IntSum](Span(counts))
    var ends = inclusive_scan[IntSum](Span(counts))
    for i in range(len(counts)):
        print(starts[i], ends[i])
