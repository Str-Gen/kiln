"""A point deletion leaves an open boundary on both sides."""
from datastructures import ContinuousInterval, IntervalBounds


def main():
    var whole = ContinuousInterval(Int(0), Int(9), IntervalBounds.closed)
    var cut = ContinuousInterval(Int(4), Int(4), IntervalBounds.closed)
    var pieces = whole.difference(cut)
    for part in pieces:
        print(part.lower(), part.upper(), part.bounds(), 4 in part)
