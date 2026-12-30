"""Classify samples and use the same test to select a bounded prefix."""
from std.collections import ImmSpan, MutSpan
from datastructures import (
    ContinuousInterval,
    IntervalBounds,
    IntervalPredicate,
    copy_if,
)


def main():
    var window = ContinuousInterval(
        Int32(4), Int32(7), IntervalBounds.left_open
    )
    var samples: List[Int32] = [4, 5, 6, 7, 8, 4, 7, 6, 2]
    var inside = IntervalPredicate(window)
    var page = List[Int32](length=3, fill=0)
    var counts = copy_if[4](ImmSpan(samples), MutSpan(page), inside)
    print(Int32(4) in window, inside.count[4](ImmSpan(samples)))
    print(page, counts.consumed())
