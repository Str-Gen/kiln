"""Fill a one-point hole between two open intervals."""

from datastructures import (
    ContinuousInterval,
    ContinuousIntervalSet,
    IntervalBounds,
)


def main():
    var s = ContinuousIntervalSet[Int]()
    s.add(ContinuousInterval(1, 3, IntervalBounds.open))
    s.add(ContinuousInterval(3, 8, IntervalBounds.open))
    print(len(s))
    s.add(ContinuousInterval(3, 3, IntervalBounds.closed))
    for component in s.ranges():
        print(component.lower(), component.upper(), component.bounds())
