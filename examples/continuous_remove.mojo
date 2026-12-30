"""Preserve both endpoints of an open cut."""

from datastructures import (
    ContinuousInterval,
    ContinuousIntervalSet,
    IntervalBounds,
)


def main():
    var s = ContinuousIntervalSet[Int]()
    s.add(ContinuousInterval(1, 9, IntervalBounds.closed))
    s.remove(ContinuousInterval(1, 9, IntervalBounds.open))
    for point in s.ranges():
        print(point.lower(), point.upper(), point.bounds())
