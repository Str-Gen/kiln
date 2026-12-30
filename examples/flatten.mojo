"""Skip empty rows and borrow elements in source order."""
from std.collections import ImmSpan
from datastructures import flatten


def main() raises:
    var rows: List[List[Int]] = [[1, 2], [], [3], [4, 5]]
    var values = flatten(ImmSpan(rows))
    print(values.count())
    for item in values:
        print(item)
