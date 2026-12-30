"""Two open endpoints leave the entire gap between them."""
from datastructures import ContinuousInterval, IntervalBounds


def main():
    var gap = ContinuousInterval(Int(1), Int(2), IntervalBounds.open)
    var instant = ContinuousInterval(Int(2), Int(2), IntervalBounds.closed)
    print(gap.lower(), gap.upper(), gap.is_empty())
    print(instant.is_singleton(), instant.bounds().includes_upper())
    print(ContinuousInterval(Int(2), Int(2)).is_empty())
