"""Keep a shared closed point alongside a nontrivial overlap."""

from datastructures import (
    ContinuousInterval,
    ContinuousIntervalSet,
    IntervalBounds,
)


def main():
    var a = ContinuousIntervalSet[Int]()
    a.add(ContinuousInterval(1, 3, IntervalBounds.closed))
    a.add(ContinuousInterval(7, 12))
    var b = ContinuousIntervalSet[Int]()
    b.add(ContinuousInterval(3, 10, IntervalBounds.closed))
    for part in a.intersection(b).ranges():
        print(part.lower(), part.upper(), part.bounds())
