"""Reject unsupported width before reading even an empty span."""
from std.collections import ImmSpan
from datastructures import ContinuousInterval, IntervalPredicate


def main():
    var points = List[UInt8]()
    var selected = IntervalPredicate(ContinuousInterval(UInt8(1), UInt8(2)))
    print(selected.count[3](ImmSpan(points)))
