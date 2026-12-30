"""A borrowed cell cannot outlive its column storage."""

from std.collections import ImmSpan
from datastructures import zip_columns


def main() raises:
    var columns: List[List[Int]] = [[1], [2]]
    var rows = zip_columns(ImmSpan(columns))
    var row = rows[0]
    ref cell = row[1]
    columns[1].append(99)
    print(cell)
