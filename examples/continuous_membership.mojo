"""A missing boundary point distinguishes inclusion from overlap."""

from std.collections import ImmSpan
from datastructures import (
    ContinuousInterval,
    ContinuousIntervalSet,
    IntervalBounds,
    count_interval_members,
)


def main():
    var s = ContinuousIntervalSet[Int32]()
    s.add(ContinuousInterval(Int32(1), Int32(5)))
    s.add(ContinuousInterval(Int32(5), Int32(9), IntervalBounds.open))
    var values: List[Int32] = [1, 2, 3, 4, 5, 6, 7, 8, 9]
    print(Int32(5) in s)
    print(ContinuousInterval(Int32(2), Int32(6)) in s)
    print(count_interval_members[8](s, ImmSpan(values)))
