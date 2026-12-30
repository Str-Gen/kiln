"""A window cannot outlive the source allocation."""
from std.collections import ImmSpan
from datastructures import sliding_windows


def main() raises:
    var items: List[Int] = [1, 2, 3]
    var part = sliding_windows(ImmSpan(items), 2)[0]
    items.append(4)
    print(part[0])
