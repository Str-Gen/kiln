"""A point in common requires inclusion on both sides."""
from datastructures import ContinuousInterval, IntervalBounds


def main():
    var a = ContinuousInterval(Int(1), Int(3), IntervalBounds.closed)
    var b = ContinuousInterval(Int(3), Int(7))
    var c = ContinuousInterval(Int(3), Int(7), IntervalBounds.open)
    var common = a.intersection(b)
    print(common.lower(), common.upper(), common.is_singleton())
    print(a.overlaps(c), a.intersection(c).is_empty())
