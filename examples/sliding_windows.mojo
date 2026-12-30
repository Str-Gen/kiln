"""Visit full windows with overlaps and an optional gap between starts."""
from std.collections import ImmSpan
from datastructures import sliding_windows


def main() raises:
    var values: List[Int] = [3, 5, 8, 13, 21, 34]
    for part in sliding_windows(ImmSpan(values), 3, step=2):
        print(part[0], part[1], part[2])
